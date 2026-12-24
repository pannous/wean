import Bridge
import Certificates.Record
/-! Answers the open questions of a file that wap exported (`wap verify --lean`): each theorem `«question <digest>»`
that stands there with `sorry` is answered by a theorem of the modules given that states exactly that; with no modules given it is
tried with Lean's tactics. The proof is checked again by the kernel in an environment that holds the export alone, and written as a record (notes/certificates.md). Records that stand in the file
already stay: a question that this very checker has answered there is not asked again, and another one, as Lean after wean, is entered as one
more checker.

    lean --run Certify.lean <export.lean> <name of the checker> <records.jsonl> [--proofs <module>]… <file of the checker>…

The modules import `Exported` and may be written by anyone: only their constants are read, none of their code is run here.
The files are those that this checker consists of. Their sha256 names it in the record; if one changes meanwhile, nothing is written.

Exit: 0 all questions answered, 1 some are open (named on stderr), 2 a wrong call. -/
open Lean Meta Elab
open Certificates (Record Checker Running axiomsOf constantFingerprint statementFingerprint assertKernel PLAIN_AXIOMS)

namespace Certify

def questionWord := "question "
/-- The format of a record whose `question` is the digest that wap itself wrote (`wap verify --lean --questions`), over all that the question
reaches. The records of a library have one of their own. -/
def QUESTION_FORMAT := 2
def heartbeats := 400000
/-- the module that holds the export, and those that hold only what the bridge proves about it -/
def exportModule := `Exported
def bridgeModules := [`Bridge]

def answers (one other : Record) : Bool := one.question? == other.question? && one.export? == other.export? && one.statement == other.statement

def union [BEq α] (one other : Array α) : Array α := one ++ other.filter (!one.contains ·)

/-- One statement, proven twice: what either proof rests on counts. -/
def together (one other : Record) : Record :=
  { one with
    axioms := union one.axioms other.axioms |>.qsort (·.name < ·.name)
    constants? := some (union (one.constants?.getD #[]) (other.constants?.getD #[]) |>.qsort (· < ·))
    checkers := union one.checkers other.checkers }

def entered (records : Array Record) (new : Record) : Array Record :=
  match records.findIdx? (answers new) with
  | some i => records.modify i (together · new)
  | none => records.push new

def readRecords (file : System.FilePath) : IO (Array Record) := do
  unless ← file.pathExists do return #[]
  (← IO.FS.lines file).mapM fun line => IO.ofExcept do
    let record : Record ← fromJson? (← Json.parse line)
    unless record.format == QUESTION_FORMAT do throw s!"{file} has a record of format {record.format}; this writes {QUESTION_FORMAT}"
    return record

inductive Answer where
  | proved (record : Record)
  | «open» (why : String)

/-- the digest in the name of a question, none for another name -/
def digestOf : Name → Option String
  | .str _ last => if last.startsWith questionWord then some (last.drop questionWord.length).toString else none
  | _ => none

/-- wap's name of a constant of the export, which stands there in the namespace `space` -/
def wapName (space name : Name) : String := (name.replacePrefix space .anonymous).toString (escape := false)

def isOf (env : Environment) (modules : List Name) (name : Name) : Bool :=
  (env.getModuleIdxFor? name).any fun index => modules.contains env.header.moduleNames[index.toNat]!

/-- Every constant that a term reaches, through types and values, as far as `goOn` goes. -/
partial def reached (env : Environment) (goOn : Name → Bool) (found : NameSet) (names : List Name) : NameSet :=
  names.foldl (init := found) fun found name =>
    if found.contains name then found else
      let found := found.insert name
      match env.find? name with
      | some info => if goOn name then reached env goOn found info.getUsedConstantsAsSet.toList else found
      | none => found

def proofOf (statement : Expr) : MetaM Expr := do
  let goal ← mkFreshExprMVar statement
  let tactic ← `(tactic| prove_export)
  -- a tactic that fails is to say so, not to go on with `sorry`
  let left ← (Term.withoutErrToSorry <| Term.withSynthesize <| Tactic.run goal.mvarId! (Tactic.withoutRecover (Tactic.evalTactic tactic *> Tactic.pruneSolvedGoals))).run'
  unless left.isEmpty do throwError "goals are left"
  let proof ← instantiateMVars goal
  if proof.hasMVar then throwError "the proof has holes"
  return proof

/-- The proof and all it needs beyond the export, checked by the kernel in an environment of the export and what it imports alone. -/
def checkedAgain (env : Environment) (base : Kernel.Environment) (name : Name) : IO Kernel.Environment := do
  let own := (reached env (fun _ => true) {} [name]).toList.filter fun name => (base.find? name).isNone
  base.replay (.ofList (own.filterMap fun name => (env.find? name).map (name, ·)))

/-! What a program does not define stands in its export as an axiom, and so does `Fail : α` for every `α`, from which anything follows.
A question may name them, so it is no fault that an answer does; but the answer is to hold for that program, not by a contradiction among
its axioms. So each use of such an axiom is to be of a type that has a value, built here of what stands around it: with those values
for the axioms, and any type with a value for each type left open, the proof is one without them. -/

/-- how deep a value is built, and how many of a type are tried for what stands behind them -/
def valueDepth := 4
def valuesTried := 16

def isOpenType (info : ConstantInfo) : MetaM Bool := forallTelescopeReducing info.type fun _ result => return result matches .sort (.succ _)

/-- Some values of a type, by its constructors and what is known here. `openTypes` has for each type left open a function that gives a value of it. -/
partial def valuesOf (openTypes : NameMap Expr) (type : Expr) (depth : Nat := valueDepth) : MetaM (Array Expr) := do
  let type ← whnf type
  if type.isForall then
    return ← forallTelescope type fun variables result => do (← valuesOf openTypes result depth).mapM (mkLambdaFVars variables ·)
  if let some known ← findLocalDeclWithType? type then return #[.fvar known]
  let .const name levels := type.getAppFn | return #[]
  if let some value := openTypes.find? name then return #[mkAppN value type.getAppArgs]
  let some (.inductInfo info) := (← getEnv).find? name | return #[]
  if depth == 0 then return #[]
  let mut found := #[]
  for constructor in info.ctors do
    let made := mkAppN (.const constructor levels) (type.getAppArgs.extract 0 info.numParams)
    found := found ++ (← applied made depth)
  (found.extract 0 valuesTried).filterM fun value => do isDefEq (← inferType value) type
where
  applied (made : Expr) (depth : Nat) : MetaM (Array Expr) := do
    let .forallE _ field .. ← whnf (← inferType made) | return #[made]
    let mut all := #[]
    for value in ← valuesOf openTypes field (depth - 1) do
      if all.size < valuesTried then all := all ++ (← applied (.app made value) depth)
    return all

def hasValue (openTypes : NameMap Expr) (type : Expr) : MetaM Bool := do
  let some value := (← valuesOf openTypes type)[0]? | return false
  let found ← ofExceptKernelException (Kernel.check (← getEnv) (← getLCtx) (← instantiateMVars value))
  ofExceptKernelException (Kernel.isDefEq (← getEnv) (← getLCtx) found type)

/-- Refuses a use of an axiom of the export whose type has no value that is found. `names` is all that the proof reaches. -/
partial def assertHarmless (names : List Name) (ofExport : Name → Bool) : MetaM Unit := do
  let env ← getEnv
  let axioms := names.filterMap fun name => if ofExport name then (env.find? name).filter (· matches .axiomInfo _) else none
  let (types, others) ← axioms.partitionM isOpenType
  let given ← types.mapM fun info => return (info.name, ← forallTelescope info.type fun variables _ => mkForallFVars variables (mkAppN (.const info.name []) variables))
  withLocalDeclsDND (given.toArray.map fun (name, type) => (name, type)) fun values => do
    let openTypes : NameMap Expr := (given.zip values.toList).foldl (init := {}) fun all ((name, _), value) => all.insert name value
    let mut doubtful : NameSet := {}
    for info in others do unless ← hasValue openTypes info.type do doubtful := doubtful.insert info.name
    let harmless (all : NameSet) : Bool := !all.any doubtful.contains
    for name in names do
      let some info := env.find? name | throwError "{name} is not known"
      if harmless info.getUsedConstantsAsSet then continue
      for term in info.type :: (info.value? (allowOpaque := true)).toList do uses openTypes doubtful name term
where
  uses (openTypes : NameMap Expr) (doubtful : NameSet) (user : Name) (term : Expr) : MetaM Unit := do
    discard <| Meta.transform term (pre := fun part => do
      let .const name _ := part.getAppFn | return .continue
      unless doubtful.contains name do return .continue
      let type ← inferType part
      unless ← hasValue openTypes type do throwError "{user} rests on the axiom {name} for a type that may have no value: {type}"
      part.getAppArgs.forM (uses openTypes doubtful user)
      return .done part)

/-- The record of a theorem that the kernel has accepted, with Lean's own axioms; refused where it rests on one that is neither
Lean's nor the export's. What the export leaves open is part of the question and stands among the constants. -/
def recordOf (kernel : Kernel.Environment) (wapName : Name → String) (ofExport : Name → Bool) (info : ConstantInfo) : Except String Record := do
  let find := kernel.find?
  let axioms ← (axiomsOf info.name).run find |>.run' {} |>.run
  let fingerprints : ExceptT String Certificates.FingerprintM Record := do
    assertKernel
    let axioms ← (axioms.filter (!ofExport ·)).mapM fun name => return { name := wapName name, fingerprint := toString (← constantFingerprint name) : Certificates.Axiom }
    return { statement := toString (← statementFingerprint info.levelParams info.type), axioms := axioms.qsort (·.name < ·.name), checkers := #[] }
  let record ← fingerprints.run { find } |>.run' {} |>.run
  for name in axioms do
    unless ofExport name || record.axioms.any fun known => PLAIN_AXIOMS.contains (name, known.fingerprint) do throw s!"it rests on {name}"
  return record

/-- The theorem among those given that states the question, letter for letter, whatever its name. -/
def givenProof? (given : Array ConstantInfo) (question : ConstantInfo) : Option Name :=
  given.find? (fun info => info.levelParams == question.levelParams && info.type == question.type) |>.map (·.name)

/-- Where the proofs come from: from theorems of modules that are given, or from Lean's tactics. -/
inductive Source where
  | given (theorems : Array ConstantInfo)
  | tactics

/-- A theorem that states the question, with the environment it stands in. -/
def proven (source : Source) (question : ConstantInfo) (digest : String) : CoreM (Environment × Name) := do
  match source with
  | .given theorems =>
    let some name := givenProof? theorems question | throwError "no theorem given states it"
    return (← getEnv, name)
  | .tactics =>
    let name := `Certify ++ .mkSimple digest
    addDecl (.thmDecl { name, levelParams := question.levelParams, type := question.type, value := ← (proofOf question.type).run' })
    return (← getEnv, name)

def answered (base : Kernel.Environment) (source : Source) (checker : Checker) (exportDigest : String) (question : ConstantInfo)
    (digest : String) : CoreM Answer := do
  try
    let (env, name) ← proven source question digest
    let checked ← checkedAgain env base name
    let wapName := wapName question.name.getPrefix
    let some (.thmInfo again) := checked.find? name | return .open "the kernel does not have the proof"
    unless again.type == question.type do return .open "the kernel has another statement"
    let all := (reached env (fun _ => true) {} [name]).toList
    let constants := all.filter (isOf env [exportModule])
    if let some asked := constants.find? fun name => (digestOf name).isSome then return .open s!"it uses the open {asked}"
    withEnv env (assertHarmless (all.filter fun name => (base.find? name).isNone || constants.contains name) (isOf env [exportModule])).run'
    match recordOf checked wapName (isOf env [exportModule]) (.thmInfo again) with
    | .error why => return .open why
    | .ok record =>
      return .proved { record with
        format := QUESTION_FORMAT
        question? := digest, export? := exportDigest, checkers := #[checker]
        constants? := some ((constants.map wapName).toArray.qsort (· < ·)) }
  catch failure => return .open (← failure.toMessageData.toString)

/-- The modules named by `--proofs`, and the arguments left. -/
def proofModules : List String → List Name × List String
  | "--proofs" :: module :: rest => let (modules, left) := proofModules rest; (module.toName :: modules, left)
  | rest => ([], rest)

def wrongCall : IO UInt32 := do
  IO.eprintln "usage: Certify <export.lean> <name of the checker> <records.jsonl> [--proofs <module>]… <file of the checker>…"
  return 2

/-- The bridge's tactics are to run, so its code and Lean's is loaded. -/
unsafe def withTactics : IO (Environment × Source) := do
  enableInitializersExecution
  return (← importModules (#[`Lean, exportModule] ++ bridgeModules |>.map ({ module := · })) {} (loadExts := true), .tactics)

/-- Nothing of the modules is to run: only their theorems are read. -/
def withProofs (modules : List Name) : IO (Environment × Source) := do
  let env ← importModules (#[exportModule] ++ modules |>.map ({ module := · })) {}
  return (env, .given (env.constants.map₁.toList.toArray.filterMap fun (name, info) => if info.isTheorem && isOf env modules name then some info else none))

unsafe def answerAll (exported checker : String) (file : System.FilePath) (modules : List Name) (program : List String) : IO UInt32 := do
  let running ← Running.start checker (program.toArray.map .mk)
  initSearchPath (← findSysroot)
  let base ← importModules #[{ module := exportModule }] {}
  let (env, source) ← if modules.isEmpty then withTactics else withProofs modules
  let exportDigest := (← Running.digestOf exported).sha256
  let questions := env.constants.map₁.toList.filterMap fun (name, info) => if isOf env [exportModule] name then (digestOf name).map (info, ·) else none
  let mut records ← readRecords file
  let mut proved := 0
  let mut leftOpen := 0
  for (question, digest) in questions do
    if records.any fun known => known.question? == digest && known.export? == exportDigest && known.checkers.contains running.checker then
      proved := proved + 1
      continue
    let context : Core.Context := { fileName := exported, fileMap := default, maxHeartbeats := heartbeats * 1000 }
    match (← (answered base.toKernelEnv source running.checker exportDigest question digest).toIO context { env }).1 with
    | .proved record =>
      records := entered records record
      proved := proved + 1
    | .open why =>
      leftOpen := leftOpen + 1
      IO.eprintln s!"open: {digest}: {why}"
  running.assertSame
  IO.FS.writeFile file (String.join (records.toList.map fun record => record.line ++ "\n"))
  IO.println s!"{proved} proved, {leftOpen} open"
  return if leftOpen == 0 then 0 else 1

end Certify

open Certify in
unsafe def main : List String → IO UInt32
  | exported :: checker :: file :: rest => do
    let (modules, program@(_ :: _)) := proofModules rest | wrongCall
    answerAll exported checker file modules program
  | _ => wrongCall
