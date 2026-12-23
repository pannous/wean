import Bridge
/-! Answers the open questions of a file that wap exported (`wap verify --lean`): each theorem `«question <digest>»`
that stands there with `sorry` is tried with Lean's tactics; what they find is checked again by the kernel in an
environment that holds the export alone, and written as a record (notes/certificates.md). Records that stand in the file
already stay; who proves a question of theirs again, as Lean does after wean, is entered as one more checker.

    lean --run Certify.lean <export.lean> <name of the checker> <records.jsonl>

Exit: 0 all questions answered, 1 some are open (named on stderr), 2 a wrong call. -/
open Lean Meta Elab

namespace Certify

def questionWord := "question "
def heartbeats := 400000
/-- the module that holds the export, and those that hold only what the bridge proves about it -/
def exportModule := `Exported
def bridgeModules := [`Bridge]
/-- What a proof may rest on besides the axioms of the export. -/
def leansAxioms : List Name := [``propext, ``Classical.choice, ``Quot.sound]

structure Checker where
  name : String
  lean : String := Lean.versionString
  deriving ToJson, FromJson, BEq

structure Record where
  format : Nat := 1
  question : String
  «export» : String
  axioms : Array String
  constants : Array String
  checkers : Array Checker
  deriving ToJson, FromJson

def Record.answers (one other : Record) : Bool := one.question == other.question && one.export == other.export

def union [BEq α] (one other : Array α) : Array α := one ++ other.filter (!one.contains ·)

/-- One statement, proven twice: what either proof rests on counts. -/
def Record.with (one other : Record) : Record :=
  { one with
    axioms := union one.axioms other.axioms |>.qsort (· < ·)
    constants := union one.constants other.constants |>.qsort (· < ·)
    checkers := union one.checkers other.checkers }

def entered (records : Array Record) (new : Record) : Array Record :=
  match records.findIdx? new.answers with
  | some i => records.modify i (·.with new)
  | none => records.push new

def readRecords (file : System.FilePath) : IO (Array Record) := do
  unless ← file.pathExists do return #[]
  (← IO.FS.lines file).mapM fun line => IO.ofExcept (Json.parse line >>= fromJson?)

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

def answered (base : Kernel.Environment) (checker exportDigest : String) (question : ConstantInfo) (digest : String) : CoreM Answer := do
  let name := `Certify ++ .mkSimple digest
  try
    let proof ← (proofOf question.type).run'
    addDecl (.thmDecl { name, levelParams := question.levelParams, type := question.type, value := proof })
    let env ← getEnv
    let checked ← checkedAgain env base name
    let some (.thmInfo again) := checked.find? name | return .open "the kernel does not have the proof"
    unless again.type == question.type do return .open "the kernel has another statement"
    let all := reached env (fun _ => true) {} [name]
    let axioms := all.toList.filter fun name => (env.find? name).any (·.isAxiom)
    if let some other := axioms.find? fun name => !leansAxioms.contains name && !isOf env [exportModule] name then
      return .open s!"it rests on {other}"
    let constants := all.toList.filter (isOf env [exportModule])
    if let some asked := constants.find? fun name => (digestOf name).isSome then return .open s!"it uses the open {asked}"
    let texts (names : List Name) := (names.map wapName).toArray.qsort (· < ·)
    return .proved { question := digest, «export» := exportDigest, axioms := texts axioms, constants := texts constants, checkers := #[{ name := checker }] }
  catch failure => return .open (← failure.toMessageData.toString)

def digestOfFile (file : String) : IO String := do
  let said ← IO.Process.run { cmd := "shasum", args := #["-a", "256", file] }
  return (said.takeWhile (· != ' ')).toString

end Certify

open Certify in
unsafe def main : List String → IO UInt32
  | [exported, checker, file] => do
    initSearchPath (← findSysroot)
    let base ← importModules #[{ module := exportModule }] {}
    enableInitializersExecution
    let env ← importModules (#[`Lean, exportModule] ++ bridgeModules |>.map ({ module := · })) {} (loadExts := true)
    let exportDigest ← digestOfFile exported
    let questions := env.constants.map₁.toList.filterMap fun (name, info) => if isOf env [exportModule] name then (digestOf name).map (info, ·) else none
    let mut records ← readRecords file
    let mut proved := 0
    let mut leftOpen := 0
    for (question, digest) in questions do
      let context : Core.Context := { fileName := exported, fileMap := default, maxHeartbeats := heartbeats * 1000 }
      match (← (answered base.toKernelEnv checker exportDigest question digest).toIO context { env }).1 with
      | .proved record =>
        records := entered records record
        proved := proved + 1
      | .open why =>
        leftOpen := leftOpen + 1
        IO.eprintln s!"open: {digest}: {why}"
    IO.FS.writeFile file (String.join (records.toList.map fun record => (toJson record).compress ++ "\n"))
    IO.println s!"{proved} proved, {leftOpen} open"
    return if leftOpen == 0 then 0 else 1
  | _ => do
    IO.eprintln "usage: Certify <export.lean> <name of the checker> <records.jsonl>"
    return 2
