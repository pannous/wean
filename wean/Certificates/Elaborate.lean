import Lean.Elab.Declaration
import Lean.Elab.Print
import Lean.OriginalConstKind
import Lean.Util.CollectAxioms
import Certificates.Record

/-!
Lean's elaborator with certificates (notes/certificates-in-lean.md). Lean's own modules stay as they are: what is here
goes into the tables where Lean keeps its built-in elaborators, before them, and calls them.
-/

namespace Certificates
open Lean Elab

structure Settings where
  /-- None are given: nothing is taken. -/
  records? : Option Records := none
  /-- Axioms besides Lean's three that a certificate may rest on. -/
  allowed : List Name := []
  writes : Bool := false
  /-- The files of the modules that lake names one by one. -/
  artifacts : NameMap ImportArtifacts := {}
  deriving Inhabited

initialize settings : IO.Ref Settings ← IO.mkRef {}
initialize known : IO.Ref Known ← IO.mkRef {}
/-- The theorems and examples that got their proof from a certificate. -/
initialize taken : IO.Ref (Array Name) ← IO.mkRef #[]
/-- As the last declaration left it. -/
initialize lastEnvironment : IO.Ref (Option Environment) ← IO.mkRef none
initialize examples : IO.Ref (Array Record) ← IO.mkRef #[]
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

def viewOf (env : Environment) : IO View := do
  let env := env.setExporting false
  let isImported name := (env.getModuleIdxFor? name).isSome
  let whole ← if env.header.isModule then importWhole env else pure env
  return {
    isImported
    find? := fun name => do
      let env := if isImported name then whole else env
      let constant ← env.findAsync? name
      match constant.kind with
      -- its proof need not be there, and nobody waits for it
      | .thm => return .thmInfo { constant.toConstantVal with value := .sort .zero }
      | .axiom => if getOriginalConstKind? env name matches some .axiom then return constant.toConstantInfo else none
      | _ => return constant.toConstantInfo }

def asking (question : FingerprintM α) : IO (Except String α) := do
  match question.run (← known.get) with
  | .ok (answer, found) =>
    known.set { imported := found.imported }
    return .ok answer
  | .error fault => return .error fault

/-! ## The axiom that stands for a certificate -/

/-- The part of a name that no source may write: before it the theorem, behind it the module and the fingerprint. -/
def RESERVED : Name := `_certificate

def axiomName (theoremName module : Name) (statement : String) : Name :=
  .str (theoremName ++ RESERVED ++ module) s!"sha256_{statement}"

def isReserved (name : Name) : Bool := name.components.contains RESERVED

/-- Lean's axioms that say what the kernel did not check. The tactics that call the compiler make some of their own. -/
def NEVER : List Name := [``sorryAx, ``Lean.ofReduceBool, ``Lean.ofReduceNat, ``Lean.trustCompiler]
def OF_THE_COMPILER : Name := `_native
def USUAL : List Name := [``propext, ``Quot.sound, ``Classical.choice]

def isNever (name : Name) : Bool := NEVER.contains name || name.components.contains OF_THE_COMPILER

/-- Whether the axiom stands in the environment as the record means it, and may be used. -/
def Axiom.isAllowed (view : View) (one : Axiom) : IO Bool := do
  if isNever one.name || !(USUAL ++ (← settings.get).allowed).contains one.name then return false
  let some (.axiomInfo _) := view.find? one.name | return false
  return (← asking (ofConstant view one.name)).toOption == some one.fingerprint

def usable? (view : View) (records : Records) (statement : String) : IO (Option Record) := do
  match records.of statement with
  | .error fault =>
    IO.eprintln s!"wean: the certificate of {statement} is not used: {fault}"
    return none
  | .ok found => found.findM? fun record => return !record.checkers.isEmpty && (← record.axioms.allM (·.isAllowed view))

/-- The record that vouches for a reserved axiom, or why none does. Its type counts, not what its name claims. -/
def vouched (view : View) (name : Name) : IO (Except String Record) := do
  let some info := view.find? name | return .error "it is not there"
  match ← asking (fingerprint view info.type) with
  | .error fault => return .error fault
  | .ok statement =>
    let some records := (← settings.get).records? | return .error "no certificates were given to look it up"
    let some record ← usable? view records statement | return .error "there is no certificate of its statement"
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
  let some records := (← settings.get).records? | return none
  let some theoremName ← Term.getDeclName? | return none
  let type ← instantiateMVars type
  if type.hasMVar || type.hasSorry then return none
  unless ← Meta.isProp type do return none
  let view ← viewOf (← getEnv)
  for (variables, statement) in ← statementsOf type do
    let .ok found ← asking (fingerprint view statement) | continue
    let some _ ← usable? view records found | continue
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

/-- What this run can say of a constant that the kernel has checked. -/
def recordOf (env : Environment) (checker : Checker) (name : Name) (type : Expr) : IO (Except String Record) := do
  let view ← viewOf env
  let statement ← match ← asking (fingerprint view type) with
    | .ok statement => pure statement
    | .error fault => return .error fault
  let mut axioms := #[]
  let mut uses := #[]
  for one in (collectAxioms name : StateM Environment _).run' env |>.run do
    if isNever one then return .error s!"it rests on {one}"
    else if isReserved one then
      match ← vouched view one with
      | .error fault => return .error s!"{one}: {fault}"
      | .ok record =>
        if record.statement == statement then return .error "it has a certificate"
        axioms := record.axioms.foldl (fun all one => if all.contains one then all else all.push one) axioms
        uses := if uses.contains record.statement then uses else uses.push record.statement
    else match ← asking (ofConstant view one) with
      | .error fault => return .error fault
      | .ok fingerprint => if !axioms.any (·.name == one) then axioms := axioms.push { name := one, fingerprint }
  return .ok { statement, axioms, checkers := #[checker], uses }

/-- The checker that signs for this run. -/
initialize ownChecker : IO.Ref Checker ← IO.mkRef { name := "wean", lean := Lean.versionString }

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
      if let .ok record ← recordOf env (← ownChecker.get) info.name info.type then examples.modify (·.push record)
    return

/-- Records of all theorems of the file that the kernel has checked, and of its examples. -/
def newRecords : IO (Array Record) := do
  let some env := ← lastEnvironment.get | return #[]
  let theorems := env.checked.get.constants.foldStage2 (fun (found : Array ConstantInfo) name info =>
    if info matches .thmInfo _ && !(privateToUserName name).isInternalDetail then found.push info else found) #[]
  let checker ← ownChecker.get
  let mut records ← examples.get
  for info in theorems do
    if let .ok record ← recordOf env checker info.name info.type then records := records.push record
  let mut seen : Std.HashSet String := {}
  let mut once := #[]
  for record in records do
    unless seen.contains record.statement do
      seen := seen.insert record.statement
      once := once.push record
  return once

/-! ## The commands -/

def elabDeclaration : Command.CommandElab := fun stx => do
  if isReserved ((← getCurrNamespace) ++ stx[1][1][0].getId) then
    throwErrorAt stx[1][1] "`{RESERVED}` in a name is reserved for what is taken from a certificate"
  let given ← settings.get
  let env ← getEnv
  let stx := if given.records?.isSome then withMarkedBody env stx else stx
  try Command.elabDeclaration stx
  finally
    lastEnvironment.set (← getEnv)
    if given.writes then
      if debug.skipKernelTC.get (← getOptions) then isUnchecked.set true
      if stx[1].isOfKind ``Parser.Command.example then writeExample

def describe (view : View) (name : Name) : IO MessageData := do
  match ← vouched view name with
  | .error fault => return m!"'{.ofConstName name}' claims a certificate that nothing here vouches for: {fault}"
  | .ok record =>
    let axioms := record.axioms.toList.map (MessageData.ofConstName ·.name)
    let checkers := ", ".intercalate (record.checkers.toList.map (·.toText))
    return m!"'{.ofConstName name}' is taken from a certificate; checked by {checkers}; its proof depends on axioms: {axioms}"

def elabPrintAxioms : Command.CommandElab := fun stx => do
  Command.elabPrintAxioms stx
  let some name := stx.getArgs.back? | return
  for constant in ← Command.liftCoreM (realizeGlobalConst name) do
    for one in ← collectAxioms constant do
      if isReserved one then withRef stx[0] do logInfo (← describe (← viewOf (← getEnv)) one)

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
