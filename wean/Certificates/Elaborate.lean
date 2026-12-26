import Lean.Elab.Declaration
import Lean.Elab.Print
import Lean.OriginalConstKind
import Lean.Util.CollectAxioms
import Certificates.Given
import Certificates.Library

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
  /-- Who signs for the records of this run, if it is to write any. -/
  writer? : Option Running := none
  /-- What the file imports, as it says itself or as lake says. -/
  imports : Array Import := #[]
  /-- The files of the modules that lake names one by one. -/
  artifacts : NameMap ImportArtifacts := {}
  deriving Inhabited

initialize settings : IO.Ref Settings ← IO.mkRef {}
/-- The fingerprints of imported constants, whose meaning cannot change while a file is read. -/
initialize known : IO.Ref Table ← IO.mkRef {}
/-- For each theorem and example that got its proof from a certificate, whose word that is. -/
initialize taken : IO.Ref (Array Voucher) ← IO.mkRef #[]
/-- As the last declaration left it. -/
initialize lastEnvironment : IO.Ref (Option Environment) ← IO.mkRef none
/-- An example is gone from the environment when its command ends: it as a theorem, and what it alone needs. -/
structure Example where
  itself : TheoremVal
  helpers : Array ConstantInfo
initialize examples : IO.Ref (Array Example) ← IO.mkRef #[]

/-! ## What a statement means -/

/-- What the file imports, loaded apart from it and with all that is hidden from it: a module sees other modules without their
hidden bodies, which a statement means all the same. -/
initialize wholeImports : IO.Ref (Option Environment) ← IO.mkRef none

def importWhole : IO Environment := do
  if let some whole := ← wholeImports.get then return whole
  let { imports, artifacts, .. } ← settings.get
  let whole ← importModules imports {} (arts := artifacts)
  wholeImports.set whole
  return whole

/-- A view of what a file can name and of all that this means, and which of it an import shows to the file. -/
structure Sight extends View where
  isImported : Name → Bool

def sightOf (env : Environment) : IO Sight := do
  let env := env.setExporting false
  let isIn (env : Environment) (name : Name) := (env.getModuleIdxFor? name).isSome
  let whole ← if env.header.isModule then importWhole else pure env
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

/-- The constant that a key of the table is about: a block of inductive types is kept below the name of its first. -/
def constantOf (key : Name) : Name := if key matches .num (.str _ "") _ then key.getPrefix.getPrefix else key

/-- The answer in an environment whose kernel computes with Lean's own constants, else a refusal. -/
def asking (sight : Sight) (question : ExceptT String FingerprintM Digest) : IO (Except String Digest) := do
  let (answer, table) := (do assertKernel; question : ExceptT String FingerprintM Digest).run.run sight.toView |>.run (← known.get)
  known.set (table.filter fun key _ => sight.isImported (constantOf key))
  return answer

def fingerprintOf (sight : Sight) (statement : Expr) : IO (Except String Digest) :=
  asking sight (statementFingerprint (collectLevelParams {} statement).params.toList statement)

/-! ## The axiom that stands for a certificate -/

/-- The part of a name that no source may write: before it the theorem, behind it the module, the fingerprint and whose word it is. -/
def RESERVED : Name := `_certificate

def axiomName (theoremName module : Name) (statement : Digest) (voucher : Voucher) : Name :=
  .str (.str (theoremName ++ RESERVED ++ module) s!"sha256_{statement}") voucher.part

/-- In what Lean keeps of a constant's axioms this name stands for all certificates of one voucher that took the place of proofs in a library
written without them (Bare.lean): there may be thousands. -/
def marker (voucher : Voucher) : Name := .str RESERVED voucher.part

/-- Whose word it is by its name. -/
def claimedVoucher? : Name → Option Voucher
  | .str _ last => Voucher.all.find? (·.part == last)
  | _ => none

def isReserved (name : Name) : Bool := name.components.contains RESERVED

/-- Whether a record's axiom is one of Lean's three, or one that the reader allows and that stands here as the record means it. -/
def Axiom.isAllowed (sight : Sight) (one : Axiom) : IO Bool := do
  if PLAIN_AXIOMS.any fun (name, fingerprint) => toString name == one.name && fingerprint == one.fingerprint then return true
  let some name := (← settings.get).allowed.find? (toString · == one.name) | return false
  unless !Library.isForbidden name && sight.declaredAs name matches some .axiom do return false
  return (← asking sight (constantFingerprint name)).toOption.map toString == some one.fingerprint

def usable? (sight : Sight) (given : Given) (statement : Digest) : IO (Option (Voucher × Record)) :=
  (given.find statement).findM? fun (_, record) => return !record.checkers.isEmpty && (← record.axioms.allM (·.isAllowed sight))

/-- The record that vouches for a reserved axiom, or why none does. Its type counts, not what its name claims. -/
def vouched (sight : Sight) (name : Name) : IO (Except String (Voucher × Record)) := do
  let some info := sight.find name | return .error "it is not there"
  match ← fingerprintOf sight info.type with
  | .error fault => return .error fault
  | .ok statement =>
    let some given := (← settings.get).given? | return .error "no certificates were given to look it up"
    let some found ← usable? sight given statement | return .error "there is no certificate of its statement"
    return .ok found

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
    let some (voucher, _) ← usable? sight given found | continue
    let name := axiomName theoremName (← getMainModule) found voucher
    let levelParams := (collectLevelParams {} statement).params.toList
    addDecl (.axiomDecl { name, levelParams, type := statement, isUnsafe := false })
    taken.modify (·.push voucher)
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

/-! The environment of a file is no witness: its own elaborators can put into it what no kernel has seen. The kernel checks all of the
file's constants once more, on the imports alone, and only what it then has gets a record. -/

/-- Each stands there once. -/
def withOne [BEq α] (all : Array α) (one : α) : Array α := if all.contains one then all else all.push one

/-- The record of a theorem that the kernel has. For what comes from a certificate stand its axioms. -/
def recordOf (checker : Checker) (module : Name) (isImported : Name → Bool) (t : TheoremVal) : StateT Library.State IO (Except String Record) := do
  let made ← modifyGet (Library.certify checker module t).run
  let .ok record := made | return made
  let { env, rests, fact, .. } ← get
  let view := Library.viewIn env fact
  let .ok names := (axiomsOf t.name).run.run view |>.run' rests |>.run | return .error "its axioms are not known"
  let mut axioms := #[]
  let mut uses := #[]
  for name in names, one in record.axioms do
    if isReserved name then
      match ← vouched { view with isImported } name with
      | .error fault => return .error s!"{name}: {fault}"
      | .ok (.benevolent, _) => return .error s!"it rests on what is {Voucher.benevolent.says}, which its own record could not say"
      | .ok (_, below) =>
        if below.statement == record.statement then return .error "it has a certificate"
        axioms := below.axioms.foldl withOne axioms
        uses := withOne uses below.statement
    else axioms := withOne axioms one
  return .ok { record with axioms, uses }

/-- What a file has added to its imports. -/
def ownConstants (env : Environment) : Array ConstantInfo := env.checked.get.constants.foldStage2 (fun found _ info => found.push info) #[]

/-- Of all theorems of the file and of its examples: a record, or why there is none. Fails if the kernel refuses a constant of the file. -/
def newRecords (checker : Checker) : IO (Array (Name × Except String Record)) := do
  let some last := ← lastEnvironment.get | return #[]
  let module := last.mainModule
  -- it was filled from the file's environment
  known.set {}
  let base := (← importWhole).toKernelEnv
  let isImported name := (base.find? name).isSome
  let own := ownConstants last
  let env ← base.replay (Library.byName own)
  let mut state : Library.State := { env }
  let mut records := #[]
  for info in own do
    if (privateToUserName info.name).isInternalDetail then continue
    let some (.thmInfo t) := env.find? info.name | continue
    let (record, after) ← (recordOf checker module isImported t).run state
    state := after
    records := records.push (t.name, record)
  for { itself, helpers } in ← examples.get do
    let ofExample : IO (Except String Record × Library.State) := do
      let env ← env.replay (Library.byName (helpers.push (.thmInfo itself)))
      (recordOf checker module isImported itself).run { state with env }
    match ← ofExample.toBaseIO with
    | .error fault => records := records.push (itself.name, .error (toString fault))
    | .ok (record, after) =>
      records := records.push (itself.name, record)
      -- the next example has the same name
      let stays name := (env.find? name).isSome
      state := { after with
        env, table := after.table.filter fun key _ => stays (constantOf key), rests := after.rests.filter fun name _ => stays name }
  return records

/-- The environments in which a command left its trees. -/
partial def environmentsOf : InfoTree → List Environment
  | .context (.commandCtx context) tree => context.env :: environmentsOf tree
  | .context _ tree => environmentsOf tree
  | .node _ children => children.toList.flatMap environmentsOf
  | .hole _ => []

def keepExample : Command.CommandElabM Unit := do
  let after := (← getEnv).checked.get
  for env in (← getInfoTrees).toList.flatMap environmentsOf do
    let own := (ownConstants env).filter fun info => (after.find? info.name).isNone
    let some (.defnInfo info) := own.find? (·.name matches .str _ "_example") | continue
    if ← Command.liftTermElabM (withEnv env (Meta.isProp info.type)) then
      examples.modify (·.push { itself := { info with }, helpers := own.filter (·.name != info.name) })
    return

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
    if asked.writer?.isSome && stx[1].isOfKind ``Parser.Command.example then keepExample

def describe (sight : Sight) (name : Name) : IO MessageData := do
  if let some voucher := Voucher.all.find? (marker · == name) then
    return m!"'{.ofConstName name}' stands for certificates, {voucher.says}, in place of proofs in imported modules; who wrote these modules has looked them up"
  match ← vouched sight name with
  | .error fault =>
    let claim := (claimedVoucher? name).elim "" fun voucher => s!"; by its name it is {voucher.says}"
    return m!"'{.ofConstName name}' claims a certificate that nothing here vouches for: {fault}{claim}"
  | .ok (voucher, record) =>
    let axioms := record.axioms.toList.map (·.name)
    let checkers := ", ".intercalate (record.checkers.toList.map fun checker => s!"{checker.name} with Lean {checker.lean}")
    return m!"'{.ofConstName name}' is taken from a certificate; checked by {checkers}; its proof depends on axioms: {axioms}; {voucher.says}"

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
    | true, some place => found.insert env.header.modules[place]!.module
    | _, _ => found).toList

end Certificates
