import wean.Kernel.Statement

/-!
wean's kernel as a checker of export files.

kernel <file.ndjson>…
A line for each declaration: accepted, refused (with the reason), differs (accepted, but the file states something else
beside it), or gave up (no verdict: a limit, or a form the kernel doesn't know).

kernel --proves <statement.ndjson> <proof.ndjson>
Whether the second file proves the last theorem of the first, by one line and the exit status.

kernel --proves-all <statement.ndjson> <proof.ndjson>
The same for every theorem of the first.
-/

namespace Kernel

def questions : List (String × Asked) := [("--proves", .last), ("--proves-all", .all)]
/-- The exit statuses, those of `certificates prove`. -/
def provenStatus : UInt32 := 0
def refusedStatus : UInt32 := 1
def wrongUseStatus : UInt32 := 2
def undecidedStatus : UInt32 := 3

def firstLine (text : String) : String := (text.splitOn "\n").headD ""

/-- On one line and in plain letters, others by their numbers: the names in it are an adversary's. -/
def plainly (text : String) : String :=
  text.foldl (init := "") fun made c =>
    if ' ' ≤ c && c ≤ '~' then made.push c else made ++ s!"\\u\{{String.ofList (Nat.toDigits 16 c.toNat)}}"

def Stop.why : Stop → String
  | .refused why => toString why
  | .gaveUp why => toString why

def Answer.told : Answer → UInt32 × String
  | .proven { names, axioms, compared } => (provenStatus, s!"proven: {", ".intercalate (names.map toString)}, resting on {axioms}; {compared} constants are as they were stated")
  | .stopped (.refused why) => (refusedStatus, s!"not proven: {why}")
  | .stopped (.gaveUp why) => (undecidedStatus, s!"undecided: {why}")
  | .unstated why => (wrongUseStatus, s!"no statement: {why.why}")

/-- What is declared in one file stands in the next. -/
def judgeFiles (paths : List String) : IO Unit :=
  discard <| paths.foldlM (init := {}) fun state path => do
    let tell (verdicts : List Verdict) : IO (Option Stop) := do
      verdicts.forM fun verdict => IO.println (firstLine (toString verdict))
      return none
    let (stopped, _, state) ← IO.FS.withFile ⟨path⟩ .read fun input => readLines input tell {} state
    if let some why := stopped then IO.println s!"unreadable: {why.why}"
    return state

end Kernel
open Kernel

def main (arguments : List String) : IO UInt32 := do
  let first :: rest := arguments | return 0
  let some asked := questions.lookup first
    | judgeFiles arguments
      return 0
  let [statement, proof] := rest
    | IO.eprintln s!"kernel {first} <statement.ndjson> <proof.ndjson>"
      return wrongUseStatus
  let (status, text) ← try pure (← answer asked statement proof).told catch why => pure (undecidedStatus, s!"undecided: {why}")
  IO.println (plainly text)
  return status
