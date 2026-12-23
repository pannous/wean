import Lean.Elab.Declaration
import Lean.Elab.Print
import Lean.OriginalConstKind
import Lean.Util.CollectAxioms
import Certificates.Given

/-!
Lean's elaborator with certificates (notes/certificates-in-lean.md). Lean's own modules stay as they are: what is here
goes into the tables where Lean keeps its built-in elaborators, before them, and calls them.
-/

namespace Certificates
open Lean Elab

structure Settings where
  /-- If none are given, nothing is taken. -/
  given? : Option Given := none
  /-- Axioms besides Lean's three that a certificate may rest on. -/
  allowed : List Name := []
  writes : Bool := false
  /-- The files of the modules that lake names one by one. -/
  artifacts : NameMap ImportArtifacts := {}
  deriving Inhabited

initialize settings : IO.Ref Settings ← IO.mkRef {}
/-- The fingerprints of imported constants, whose meaning cannot change while a file is read. -/
initialize known : IO.Ref Table ← IO.mkRef {}
/-- The theorems and examples that got their proof from a certificate. -/
initialize taken : IO.Ref (Array Name) ← IO.mkRef #[]
/-- As the last declaration left it. -/
initialize lastEnvironment : IO.Ref (Option Environment) ← IO.mkRef none
initialize examples : IO.Ref (Array (Name × Except String Record)) ← IO.mkRef #[]
/-- Whether the kernel was told to check nothing. -/
initialize isUnchecked : IO.Ref Bool ← IO.mkRef false

/-! ## What a statement means -/

/-- A module sees other modules without their hidden bodies, which a statement means all the same. -/
initialize wholeImports : IO.Ref (Option Environment) ← IO.mkRef none

def importWhole (env : Environment) : IO Environment := do
  if let some whole := ← wholeImports.get then return whole
  let whole ← importModules env.header.imports {} (arts := (← settings.get).artifacts)
  wholeImports.set whole
  return whole

/-- A view of what a file can name and of all that this means, and which of it an import shows to the file. -/
structure Sight extends View where
  isImported : Name → Bool

def sightOf (env : Environment) : IO Sight := do
  let env := env.setExporting false
  let isIn (env : Environment) (name : Name) := (env.getModuleIdxFor? name).isSome
  let whole ← if env.header.isModule then importWhole env else pure env
  -- a name that the file gives to its own constant while an import hides another below it means nothing certain
  let holder? name : Option Environment :=
    if isIn env name then some whole
    else if !isIn whole name then some env
    else if (env.findAsync? name).isNone then some whole
    else none
  return {
    isImported := isIn env
    declaredAs := fun name => do getOriginalConstKind? (← holder? name) name
    find := fun name => do
      let constant ← (← holder? name).findAsync? name
      -- a theorem's proof need not be there, and nobody waits for it
      if constant.kind matches .thm then return .thmInfo { constant.toConstantVal with value := .sort .zero }
      return constant.toConstantInfo }

/-- The answer in an environment whose kernel computes with Lean's own constants, else a refusal. -/
def asking (sight : Sight) (question : ExceptT String FingerprintM Digest) : IO (Except String Digest) := do
  let (answer, table) := (do assertKernel; question : ExceptT String FingerprintM Digest).run.run sight.toView |>.run (← known.get)
  -- a block of inductive types is kept below the name of its first
  known.set (table.filter fun name _ => sight.isImported (if name matches .num (.str _ "") _ then name.getPrefix.getPrefix else name))
  return answer

def fingerprintOf (sight : Sight) (statement : Expr) : IO (Except String Digest) :=
  asking sight (statementFingerprint (collectLevelParams {} statement).params.toList statement)

/-! ## The axiom that stands for a certificate -/

/-- The part of a name that no source may write: before it the theorem, behind it the module and the fingerprint. -/
def RESERVED : Name := `_certificate

def axiomName (theoremName module : Name) (statement : Digest) : Name :=
  .str (theoremName ++ RESERVED ++ module) s!"sha256_{statement}"

def isReserved (name : Name) : Bool := name.components.contains RESERVED

/-- Lean's axioms that say what the kernel did not check. The tactics that call the compiler make some of their own. -/
def NEVER : List Name := [``sorryAx, ``Lean.ofReduceBool, ``Lean.ofReduceNat, ``Lean.trustCompiler]
def OF_THE_COMPILER : Name := `_native

def isNever (name : Name) : Bool := NEVER.contains name || name.components.contains OF_THE_COMPILER

/-- Whether a record's axiom is one of Lean's three, or one that the reader allows and that stands here as the record means it. -/
def Axiom.isAllowed (sight : Sight) (one : Axiom) : IO Bool := do
  if PLAIN_AXIOMS.any fun (name, fingerprint) => toString name == one.name && fingerprint == one.fingerprint then return true
  let some name := (← settings.get).allowed.find? (toString · == one.name) | return false
  unless !isNever name && sight.declaredAs name matches some .axiom do return false
  return (← asking sight (constantFingerprint name)).toOption.map toString == some one.fingerprint

def usable? (sight : Sight) (given : Given) (statement : Digest) : IO (Option Record) :=
  (given.find statement).findM? fun record => return !record.checkers.isEmpty && (← record.axioms.allM (·.isAllowed sight))

/-- The record that vouches for a reserved axiom, or why none does. Its type counts, not what its name claims. -/
def vouched (sight : Sight) (name : Name) : IO (Except String Record) := do
  let some info := sight.find name | return .error "it is not there"
  match ← fingerprintOf sight info.type with
  | .error fault => return .error fault
  | .ok statement =>
    let some given := (← settings.get).given? | return .error "no certificates were given to look it up"
    let some record ← usable? sight given statement | return .error "there is no certificate of its statement"
    return .ok record

/-! ## Taking -/

/-- The closed statements that would prove the type here, each with the variables it is about: all that are there, and only
those that are not a section's or that the others need. -/
def statementsOf (type : Expr) : TermElabM (List (Array Expr × Expr)) := do
  let variables := (← getLCtx).foldl (init := #[]) fun found one => if one.isImplementationDetail then found else found.push one
  if variables.any (·.isLet) then return []
  let ofSection := (← read).sectionFVars.foldl (init := ({} : FVarIdSet)) fun found _ one =>
    if one.isFVar then found.insert one.fvarId! else found
  let own := variables.filter fun one => !ofSection.contains one.fvarId
  let needed := own.foldl (init := collectFVars {} type) fun found one => found.add one.fvarId
  let needed ← needed.addDependencies
  let least := variables.filter fun one => needed.fvarSet.contains one.fvarId
  let close (variables : Array LocalDecl) := do
    let variables := variables.map (·.toExpr)
    return (variables, ← instantiateMVars (← Meta.mkForallFVars variables type))
  let all ← close variables
  if least.size < variables.size then return [all, ← close least]
  return [all]

/-- The proof of a proposition that has a certificate: its axiom, applied to the variables. -/
def certified? (type : Expr) : TermElabM (Option Expr) := do
  let some given := (← settings.get).given? | return none
  let some theoremName ← Term.getDeclName? | return none
  let type ← instantiateMVars type
  if type.hasMVar || type.hasSorry then return none
  unless ← Meta.isProp type do return none
  let sight ← sightOf (← getEnv)
  for (variables, statement) in ← statementsOf type do
    let .ok found ← fingerprintOf sight statement | continue
    let some _ ← usable? sight given found | continue
    let name := axiomName theoremName (← getMainModule) found
    let levelParams := (collectLevelParams {} statement).params.toList
    addDecl (.axiomDecl { name, levelParams, type := statement, isUnsafe := false })
    taken.modify (·.push theoremName)
    return mkAppN (.const name (levelParams.map .param)) variables
  return none

/-- Stands round a body that a certificate may replace. -/
def BODY : SyntaxNodeKind := `Certificates.body

def elabBody : Term.TermElab := fun stx expected? => do
  let body := stx[0]
  let some type := expected? | Term.elabTerm body none
  -- what keeps Lean from introducing the statement's variables before it sees the body
  let type := (annotation? `noImplicitLambda type).getD type
  if let some proof ← certified? type then return proof
  let body ← if body.isOfKind ``Parser.Term.matchAltsWhereDecls then Term.expandMatchAltsWhereDecls body type else pure body
  Term.elabTerm body type

def around (body : Syntax) : Syntax :=
  mkNode ``Parser.Term.noImplicitLambda #[mkAtom "no_implicit_lambda%", mkNode BODY #[body]]

/-- The value of a theorem or example with its body marked, unless other declarations can see how it is proven: by names
declared in it, by hints for recursion, or as an equation that holds by computing. -/
def marked (value : Syntax) : Syntax :=
  if (value.find? fun part => part.isOfKind ``Parser.Term.letrec || part.isOfKind ``Parser.Tactic.letrec ||
      part.isOfKind ``Parser.Term.whereDecls).isSome then value
  else if value.isOfKind ``Parser.Command.declValSimple then
    if hasHints value[2] || value[1].getId == `rfl then value else value.setArg 1 (around value[1])
  else if value.isOfKind ``Parser.Command.declValEqns then
    if hasHints value[0][1] then value
    else mkNode ``Parser.Command.declValSimple #[mkAtomFrom value ":=", around value[0], value[0][1], mkNullNode]
  else value
where hasHints (suffix : Syntax) : Bool := suffix.getArgs.any (!·.isNone)

/-- An attribute of another library may read the proof. -/
def hasOnlyOwnAttributes (env : Environment) (modifiers : Syntax) : Bool :=
  let attributes := modifiers[1][0][1].getSepArgs.map fun one =>
    match one[1] with
    | .node _ ``Parser.Attr.simple parts => parts[0]!.getId.eraseMacroScopes
    | other => other.getKind
  attributes.all fun name => isOwn name || match getAttributeImpl env name with
    | .ok found => isOwn found.ref
    | .error _ => isOwn name
where isOwn (name : Name) : Bool := name.getRoot == `Lean

def withMarkedBody (env : Environment) (stx : Syntax) : Syntax :=
  let declaration := stx[1]
  let place? := match declaration.getKind with
    | ``Parser.Command.theorem => some 3
    | ``Parser.Command.example => some 2
    | _ => none
  match place? with
  | some place => if hasOnlyOwnAttributes env stx[0] then
      stx.setArg 1 (declaration.setArg place (marked declaration[place])) else stx
  | none => stx

/-! ## Writing -/

/-- The environment as a state is all that Lean asks for to collect axioms. -/
instance : MonadEnv (StateM Environment) where
  getEnv := get
  modifyEnv := modify

/-- Each stands there once. -/
def withOne [BEq α] (all : Array α) (one : α) : Array α := if all.contains one then all else all.push one

/-- What this run can say of a constant that the kernel has checked. -/
def recordOf (env : Environment) (checker : Checker) (name : Name) (type : Expr) : IO (Except String Record) := do
  let sight ← sightOf env
  let statement ← match ← fingerprintOf sight type with
    | .ok statement => pure (toString statement)
    | .error fault => return .error fault
  let mut axioms := #[]
  let mut uses := #[]
  for one in (collectAxioms name : StateM Environment _).run' env |>.run do
    if isNever one then return .error s!"it rests on {one}"
    else if isReserved one then
      match ← vouched sight one with
      | .error fault => return .error s!"{one}: {fault}"
      | .ok record =>
        if record.statement == statement then return .error "it has a certificate"
        axioms := record.axioms.foldl withOne axioms
        uses := withOne uses record.statement
    else match ← asking sight (constantFingerprint one) with
      | .error fault => return .error fault
      | .ok fingerprint => axioms := withOne axioms { name := toString one, fingerprint := toString fingerprint }
  let places := #[{ name := toString name, module := toString env.mainModule }]
  return .ok { statement, axioms, uses, checkers := #[checker], places }

/-- The checker that signs for this run. -/
initialize ownChecker : IO.Ref Checker ← IO.mkRef { name := "wean" }

/-- The environments in which a command left its trees. -/
partial def environmentsOf : InfoTree → List Environment
  | .context (.commandCtx context) tree => context.env :: environmentsOf tree
  | .context _ tree => environmentsOf tree
  | .node _ children => children.toList.flatMap environmentsOf
  | .hole _ => []

/-- An example is gone from the environment when its command ends. -/
def writeExample : Command.CommandElabM Unit := do
  let environments := (← getInfoTrees).toList.flatMap environmentsOf
  for env in environments do
    let found := env.checked.get.constants.foldStage2 (fun (found : Option ConstantInfo) name info =>
      if name matches .str _ "_example" then some info else found) none
    let some (.defnInfo info) := found | continue
    if ← Command.liftTermElabM (withEnv env (Meta.isProp info.type)) then
      let record ← recordOf env (← ownChecker.get) info.name info.type
      examples.modify (·.push (info.name, record))
    return

/-- Of all theorems of the file that the kernel has checked, and of its examples: a record, or why there is none. -/
def newRecords : IO (Array (Name × Except String Record)) := do
  let some env := ← lastEnvironment.get | return #[]
  let theorems := env.checked.get.constants.foldStage2 (fun (found : Array ConstantInfo) name info =>
    if info matches .thmInfo _ && !(privateToUserName name).isInternalDetail then found.push info else found) #[]
  let checker ← ownChecker.get
  return (← examples.get) ++ (← theorems.mapM fun info => return (info.name, ← recordOf env checker info.name info.type))

/-! ## The commands -/

def elabDeclaration : Command.CommandElab := fun stx => do
  if isReserved ((← getCurrNamespace) ++ stx[1][1][0].getId) then
    throwErrorAt stx[1][1] "`{RESERVED}` in a name is reserved for what is taken from a certificate"
  let asked ← settings.get
  let env ← getEnv
  let stx := if asked.given?.isSome then withMarkedBody env stx else stx
  try Command.elabDeclaration stx
  finally
    lastEnvironment.set (← getEnv)
    if asked.writes then
      if debug.skipKernelTC.get (← getOptions) then isUnchecked.set true
      if stx[1].isOfKind ``Parser.Command.example then writeExample

def describe (sight : Sight) (name : Name) : IO MessageData := do
  match ← vouched sight name with
  | .error fault => return m!"'{.ofConstName name}' claims a certificate that nothing here vouches for: {fault}"
  | .ok record =>
    let axioms := record.axioms.toList.map (·.name)
    let checkers := ", ".intercalate (record.checkers.toList.map fun checker => s!"{checker.name} with Lean {checker.lean}")
    return m!"'{.ofConstName name}' is taken from a certificate; checked by {checkers}; its proof depends on axioms: {axioms}"

def elabPrintAxioms : Command.CommandElab := fun stx => do
  Command.elabPrintAxioms stx
  let some name := stx.getArgs.back? | return
  for constant in ← Command.liftCoreM (realizeGlobalConst name) do
    for one in ← collectAxioms constant do
      if isReserved one then withRef stx[0] do logInfo (← describe (← sightOf (← getEnv)) one)

/-- Before Lean's own of the same names, for Lean asks by name which of them are incremental. -/
def install : IO Unit := do
  Command.commandElabAttribute.addBuiltin ``Parser.Command.declaration ``Command.elabDeclaration elabDeclaration
  Command.commandElabAttribute.addBuiltin ``Parser.Command.printAxioms ``Command.elabPrintAxioms elabPrintAxioms
  Term.termElabAttribute.addBuiltin BODY ``elabBody elabBody

/-- The modules imported by the file that hold theorems taken from certificates. -/
def importedReserved : IO (List Name) := do
  let some env := ← lastEnvironment.get | return []
  return (env.constants.map₁.fold (init := ({} : NameSet)) fun found name _ =>
    match isReserved name, env.getModuleIdxFor? name with
    | true, some place => found.insert env.header.moduleNames[place]!
    | _, _ => found).toList

end Certificates
