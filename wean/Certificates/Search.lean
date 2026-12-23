import Certificates.Library
/-! The index over the records of a library, and the question whether a statement is proven there already. -/
open Lean Elab System
namespace Certificates.Search

/-- The records of a module's file, and its summary. -/
def readModule (file : FilePath) : IO (Array Record × Library.Summary) := do
  let lines ← IO.FS.lines file
  let some last := lines.back? | throw <| .userError s!"{file} is empty"
  let summary : Library.Summary ← IO.ofExcept ((Json.parse last >>= fromJson?).mapError fun e => s!"{file} is not whole: {e}")
  return (← lines.pop.mapM fun line => IO.ofExcept ((Record.ofLine? line).mapError fun e => s!"{file}: {e}"), summary)

/-- A module was checked on top of its imports, so its records count only with theirs. -/
def make (index : FilePath) (folders : List String) : IO Unit := do
  let mut records := #[]
  let mut summaries := #[]
  for folder in folders do for entry in ← FilePath.readDir folder do
    if entry.path.extension == some "records" then
      let (found, summary) ← readModule entry.path
      records := records ++ found
      summaries := summaries.push summary
  let states : Std.HashMap String String := summaries.foldl (fun all s => all.insert s.module s.state) {}
  for s in summaries do for (name, state) in s.imports do
    unless states[name]? == some state do throw <| .userError s!"{s.module} was checked on a {name} that no record is of"
  (← IO.ofExcept (Index.ofRecords records)).save index
  let refused := summaries.foldl (init := ({} : Std.HashMap String Nat)) fun all s => s.refused.foldl (init := all) fun all (why, n) => all.alter why fun m => some (m.getD 0 + n)
  IO.println s!"{summaries.size} modules, {summaries.foldl (fun n s => n + s.theorems) 0} theorems, {records.size} records, {summaries.foldl (fun n s => n + s.milliseconds) 0 / 1000} s of checking"
  for (why, n) in refused.toArray.qsort (·.2 > ·.2) do IO.println s!"{n} without: {why}"

/-- How often an index is asked, to say how long once takes. -/
def TRIALS := 10000

def count (file : FilePath) : IO Unit := do
  let start ← IO.monoNanosNow
  let index ← Index.load file
  let mapped ← IO.monoNanosNow
  let mut statements := 0
  let mut many := 0
  let mut names := 0
  let mut most : Record := default
  for row in [0:index.size] do
    if row == 0 || index.digestAt row != index.digestAt (row - 1) then statements := statements + 1
    let record := index.recordAt row
    names := names + record.places.size
    if record.places.size > 1 then many := many + 1
    if record.places.size > most.places.size then most := record
  let step := index.size / TRIALS + 1
  let asked ← IO.monoNanosNow
  let mut found := 0
  for i in [0:TRIALS] do found := found + (index.find (index.digestAt (i * step % index.size))).size
  let done ← IO.monoNanosNow
  IO.println s!"{index.size} records of {statements} statements with {names} names; {many} have more than one name, the most {most.places.size}: {(most.places.extract 0 3).map (·.name)}"
  IO.println s!"{(← file.metadata).byteSize} bytes, mapped in {(mapped - start) / 1000} µs; found one of {found} in {(done - asked) / TRIALS / 1000} µs"
  for ground in index.grounds do IO.println s!"rests on {ground.axioms.map (·.name)}, checked by {ground.checkers.map (·.name)}"

/-- The type of a theorem, or what stands in the text, with its universes. -/
def statementOf (theorems : Array Name) (text : String) : Command.CommandElabM (List Name × Expr) := do
  if let some c := theorems[0]? then
    let info ← Command.liftCoreM (getConstInfo c)
    return (info.levelParams, info.type)
  let syntax_ ← match Parser.runParserCategory (← getEnv) `term text with
    | .ok s => pure s
    | .error e => throwError e
  Command.runTermElabM fun _ => Term.withAutoBoundImplicit do
    let type ← Term.elabType syntax_
    Term.synthesizeSyntheticMVarsNoPostponing
    let type ← Term.levelMVarToParam (← instantiateMVars type)
    let type ← Meta.mkForallFVars (← Term.addAutoBoundImplicits #[] none) type
    unless ← Meta.isProp type do throwError "this is no statement"
    return ((collectLevelParams {} type).params.toList, type)

/-- Prints the records of a statement. Exit 0: proven, 1: not in the index. -/
def find (file : FilePath) (imports theorems : Array Name) (text : String) : IO UInt32 := do
  let index ← Index.load file
  unsafe enableInitializersExecution
  let env ← importModules ((if imports.isEmpty then #[`Init] else imports).map ({ module := · })) {} (loadExts := true)
  let context : Command.Context := { fileName := "<statement>", fileMap := .ofString text, snap? := none, cancelTk? := none }
  let (parameters, type) ← match ← ((statementOf theorems text).run context |>.run (Command.mkState env)).toIO' with
    | .ok (found, _) => pure found
    | .error e => throw <| .userError (← e.toMessageData.toString)
  let (digest, _) := ((statementFingerprint parameters type).run.run (viewOf env)).run {} |>.run
  let digest ← IO.ofExcept digest
  let records := index.find digest
  IO.println s!"{digest}"
  for record in records do
    IO.println s!"proven, resting on {record.axioms.map (·.name)}, checked by {record.checkers.map (·.name)}"
    for place in record.places do IO.println s!"  {place.name}  ({place.module})"
  if records.isEmpty then IO.println "not in this index"
  return if records.isEmpty then 1 else 0
end Certificates.Search
