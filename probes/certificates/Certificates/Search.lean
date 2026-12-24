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

def readFolders (folders : List String) : IO (Array Record × Array Library.Summary) := do
  let mut records := #[]
  let mut summaries := #[]
  for folder in folders do for entry in ← FilePath.readDir folder do
    if entry.path.extension == some "records" then
      let (found, summary) ← readModule entry.path
      records := records ++ found
      summaries := summaries.push summary
  return (records, summaries)

/-- The counts for each library, and why theorems have no record. -/
def report (summaries : Array Library.Summary) : IO Unit := do
  let line (what : String) (of : Array Library.Summary) : IO Unit := do
    let sum (f : Library.Summary → Nat) := of.foldl (fun n s => n + f s) 0
    IO.println s!"{what}: {of.size} modules, {sum (·.theorems)} theorems, {sum fun s => s.refused.foldl (fun n r => n + r.2) 0} without a record, {sum (·.milliseconds) / 1000} s of checking"
  let rootOf (s : Library.Summary) : String := (s.module.splitOn ".").head!
  for root in (summaries.map rootOf).toList.eraseDups do line root (summaries.filter (rootOf · == root))
  line "all" summaries
  let refused := summaries.foldl (init := ({} : Std.HashMap String Nat)) fun all s => s.refused.foldl (init := all) fun all (why, n) => all.alter why fun m => some (m.getD 0 + n)
  for (why, n) in refused.toArray.qsort (·.2 > ·.2) do IO.println s!"{n} without: {why}"

/-- What the checkers say of each module. -/
def byModule (summaries : Array Library.Summary) : Std.HashMap String (Array Library.Summary) :=
  summaries.foldl (fun all s => all.alter s.module fun known => some ((known.getD #[]).push s)) {}

/-- One record for what several checkers say alike of one theorem, and a line for each theorem and module on which they are not at one. -/
def joined (records : Array Record) (summaries : Array Library.Summary) : Array Record × Array String := Id.run do
  let mut findings := #[]
  let checked := byModule summaries
  let checkers := (summaries.map (·.checker)).toList.eraseDups
  for (module, all) in checked do
    let without := checkers.filter fun c => !all.any (·.checker == c)
    unless without.isEmpty do findings := findings.push s!"{module} was not checked by {without.map (·.name)}"
  let mut byPlace : Std.HashMap Place (Array Record) := {}
  for r in records do for place in r.places do byPlace := byPlace.alter place fun all => some ((all.getD #[]).push r)
  let mut result := Array.mkEmpty byPlace.size
  for (place, all) in byPlace do
    let same (a b : Record) := a.statement == b.statement && a.axioms == b.axioms && a.uses == b.uses
    let says (r : Record) := s!"{r.checkers.map (·.name)}: {r.statement} on {r.axioms.map (·.name)}"
    let mut distinct : Array Record := #[]
    for r in all do match distinct.findIdx? (same r) with
      | some i => distinct := distinct.modify i fun d => { d with checkers := d.checkers ++ r.checkers }
      | none => distinct := distinct.push { r with places := #[place] }
    if distinct.size > 1 then findings := findings.push s!"{place.name} of {place.module}: {distinct.map says}"
    let silent := (checked.getD place.module #[]).filter fun s => !all.any (·.checkers.contains s.checker)
    unless silent.isEmpty do findings := findings.push s!"{place.name} of {place.module} has no record of {silent.map (·.checker.name)}"
    for r in distinct do result := result.push { r with checkers := r.checkers.qsort (·.name < ·.name) }
  return (result, findings.qsort (· < ·))

/-- The modules whose own files are not the same to each checker: a compiler may share the parts of a proof otherwise. That is no
difference in what is proven, as the records are compared one by one. A module on top of such a one is not named: its imports differ already. -/
def ofOtherFiles (summaries : Array Library.Summary) : Array String :=
  (byModule summaries).fold (init := #[]) (fun found module all =>
    if all.all (·.state == all[0]!.state) || !all.all (·.imports == all[0]!.imports) then found else found.push module) |>.qsort (· < ·)

/-- The counts of each checker, and where they are not at one; whether they are. -/
def compare (summaries : Array Library.Summary) (findings : Array String) : IO Bool := do
  for checker in (summaries.map (·.checker)).toList.eraseDups do
    IO.println s!"{checker.name}:"
    report (summaries.filter (·.checker == checker))
  let others := ofOtherFiles summaries
  unless others.isEmpty do IO.println s!"{others.size} modules in other files to each checker, beside what is built on them: {", ".intercalate others.toList}"
  IO.println s!"{findings.size} differences between the checkers"
  for f in findings do IO.println s!"differs: {f}"
  return findings.isEmpty

/-- A module was checked on top of its imports, so its records count only with those of its imports, by the same checker. -/
def make (index : FilePath) (folders : List String) : IO Bool := do
  let (records, summaries) ← readFolders folders
  let states : Std.HashMap (Checker × String) String := summaries.foldl (fun all s => all.insert (s.checker, s.module) s.state) {}
  for s in summaries do for (name, state) in s.imports do
    unless states[(s.checker, name)]? == some state do throw <| .userError s!"{s.module} was checked by {s.checker.name} on a {name} that it has no records of"
  let (records, findings) := joined records summaries
  (← IO.ofExcept (Index.ofRecords records)).save index
  compare summaries findings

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
  let isPlain (ground : Ground) : Bool := ground.axioms.all fun a => PLAIN_AXIOMS.any fun (name, fingerprint) => toString name == a.name && fingerprint == a.fingerprint
  let mut rows := Array.replicate index.grounds.size 0
  for row in [0:index.size] do rows := rows.modify (index.groundAt row) (· + 1)
  let mut others := 0
  for ground in index.grounds, number in rows do
    if isPlain ground then IO.println s!"{number} rest on {ground.axioms.map (·.name)}, checked by {ground.checkers.map (·.name)}" else others := others + number
  IO.println s!"{others} rest on other axioms, which a reader has to allow"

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
