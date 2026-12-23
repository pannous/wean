import Bridge
/-! Answers the open questions of a file that wap exported (`wap verify --lean`): each theorem `«question <digest>»`
that stands there with `sorry` is tried with Lean's tactics; what they find is checked again by the kernel in an
environment that holds the export alone, and written as a record (notes/certificates.md).

    lean --run Certify.lean <export.lean> <commit of wean> <records.jsonl>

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
  deriving ToJson

structure Record where
  format : Nat := 1
  question : String
  «export» : String
  axioms : Array String
  constants : Array String
  checkers : Array Checker
  deriving ToJson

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
  let (left, _) ← runTactic goal.mvarId! tactic
  unless left.isEmpty do throwError "goals are left"
  let proof ← instantiateMVars goal
  if proof.hasMVar then throwError "the proof has holes"
  return proof

/-- The proof and all it needs beyond the export, checked by the kernel in an environment of the export and what it imports alone. -/
def checkedAgain (env : Environment) (base : Kernel.Environment) (name : Name) : IO Kernel.Environment := do
  let own := (reached env (fun _ => true) {} [name]).toList.filter fun name => (base.find? name).isNone
  base.replay (.ofList (own.filterMap fun name => (env.find? name).map (name, ·)))

def answered (base : Kernel.Environment) (wean exportDigest : String) (question : ConstantInfo) (digest : String) : CoreM Answer := do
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
    return .proved { question := digest, «export» := exportDigest, axioms := texts axioms, constants := texts constants, checkers := #[{ name := s!"wean {wean}" }] }
  catch failure => return .open (← failure.toMessageData.toString)

def digestOfFile (file : String) : IO String := do
  let said ← IO.Process.run { cmd := "shasum", args := #["-a", "256", file] }
  return (said.takeWhile (· != ' ')).toString

end Certify

open Certify in
unsafe def main : List String → IO UInt32
  | [exported, wean, records] => do
    initSearchPath (← findSysroot)
    let base ← importModules #[{ module := exportModule }] {}
    enableInitializersExecution
    let env ← importModules (#[`Lean, exportModule] ++ bridgeModules |>.map ({ module := · })) {} (loadExts := true)
    let exportDigest ← digestOfFile exported
    let questions := env.constants.map₁.toList.filterMap fun (name, info) => if isOf env [exportModule] name then (digestOf name).map (info, ·) else none
    let mut lines := #[]
    let mut leftOpen := 0
    for (question, digest) in questions do
      let context : Core.Context := { fileName := exported, fileMap := default, maxHeartbeats := heartbeats * 1000 }
      match (← (answered base.toKernelEnv wean exportDigest question digest).toIO context { env }).1 with
      | .proved record => lines := lines.push (toJson record).compress
      | .open why =>
        leftOpen := leftOpen + 1
        IO.eprintln s!"open: {digest}: {why}"
    IO.FS.writeFile records (String.join (lines.toList.map (· ++ "\n")))
    IO.println s!"{lines.size} proved, {leftOpen} open"
    return if leftOpen == 0 then 0 else 1
  | _ => do
    IO.eprintln "usage: Certify <export.lean> <commit of wean> <records.jsonl>"
    return 2
