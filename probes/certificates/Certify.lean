import Bridge
import Certificates.Record
/-! Answers the open questions of a file that wap exported (`wap verify --lean`): each theorem `«question <digest>»`
that stands there with `sorry` is tried with Lean's tactics; what they find is checked again by the kernel in an
environment that holds the export alone, and written as a record (notes/certificates.md). Records that stand in the file
already stay; who proves a question of theirs again, as Lean does after wean, is entered as one more checker.

    lean --run Certify.lean <export.lean> <name of the checker> <records.jsonl> <file of the checker>…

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

/-- wap's name of a constant of the export, which stands there in the namespace `Wap` -/
def wapName (name : Name) : String := (name.replacePrefix `Wap .anonymous).toString (escape := false)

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

/-- The record of a theorem that the kernel has accepted; refused where it rests on an axiom that is neither Lean's own nor the export's. -/
def recordOf (kernel : Kernel.Environment) (ofExport : Name → Bool) (info : ConstantInfo) : Except String Record := do
  let find := kernel.find?
  let axioms ← (axiomsOf info.name).run find |>.run' {} |>.run
  let fingerprints : ExceptT String Certificates.FingerprintM Record := do
    assertKernel
    let axioms ← axioms.mapM fun name => return { name := wapName name, fingerprint := toString (← constantFingerprint name) : Certificates.Axiom }
    return { statement := toString (← statementFingerprint info.levelParams info.type), axioms := axioms.qsort (·.name < ·.name), checkers := #[] }
  let record ← fingerprints.run { find } |>.run' {} |>.run
  for name in axioms do
    unless ofExport name || record.axioms.any fun known => PLAIN_AXIOMS.contains (name, known.fingerprint) do throw s!"it rests on {name}"
  return record

def answered (base : Kernel.Environment) (checker : Checker) (exportDigest : String) (question : ConstantInfo) (digest : String) : CoreM Answer := do
  let name := `Certify ++ .mkSimple digest
  try
    let proof ← (proofOf question.type).run'
    addDecl (.thmDecl { name, levelParams := question.levelParams, type := question.type, value := proof })
    let env ← getEnv
    let checked ← checkedAgain env base name
    let some (.thmInfo again) := checked.find? name | return .open "the kernel does not have the proof"
    unless again.type == question.type do return .open "the kernel has another statement"
    let constants := (reached env (fun _ => true) {} [name]).toList.filter (isOf env [exportModule])
    if let some asked := constants.find? fun name => (digestOf name).isSome then return .open s!"it uses the open {asked}"
    match recordOf checked (isOf env [exportModule]) (.thmInfo again) with
    | .error why => return .open why
    | .ok record =>
      return .proved { record with
        format := QUESTION_FORMAT
        question? := digest, export? := exportDigest, checkers := #[checker]
        constants? := some ((constants.map wapName).toArray.qsort (· < ·)) }
  catch failure => return .open (← failure.toMessageData.toString)

end Certify

open Certify in
unsafe def main : List String → IO UInt32
  | exported :: checker :: file :: program@(_ :: _) => do
    let running ← Running.start checker (program.toArray.map .mk)
    initSearchPath (← findSysroot)
    let base ← importModules #[{ module := exportModule }] {}
    enableInitializersExecution
    let env ← importModules (#[`Lean, exportModule] ++ bridgeModules |>.map ({ module := · })) {} (loadExts := true)
    let exportDigest := (← Running.digestOf exported).sha256
    let questions := env.constants.map₁.toList.filterMap fun (name, info) => if isOf env [exportModule] name then (digestOf name).map (info, ·) else none
    let mut records ← readRecords file
    let mut proved := 0
    let mut leftOpen := 0
    for (question, digest) in questions do
      let context : Core.Context := { fileName := exported, fileMap := default, maxHeartbeats := heartbeats * 1000 }
      match (← (answered base.toKernelEnv running.checker exportDigest question digest).toIO context { env }).1 with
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
  | _ => do
    IO.eprintln "usage: Certify <export.lean> <name of the checker> <records.jsonl> <file of the checker>…"
    return 2
