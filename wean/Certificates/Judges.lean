import Certificates.Proof
/-! Who judges a proof from someone who may lie (notes/foolproof-certificates.md): each kernel in a process of its own, with a limit of time and of
memory, and all have to agree. What reaches a limit is neither proven nor refused. -/
open Lean System
namespace Certificates.Judges
open Proof

/-- What one process may take. -/
structure Limits where
  seconds : Nat := 600
  megabytes : Nat := 4096

def MEGABYTE := 1024 * 1024
/-- How often a process is looked at. -/
def GLANCE_MILLISECONDS : UInt32 := 100
/-- After so many glances all its memory is counted. -/
def GLANCES := 30
def COPIED_AT_ONCE : USize := 1048576
/-- How much of a text that the sender may have a hand in is shown. -/
def MOST_SHOWN := 500
/-- From here on a status says nothing about the file: the shell found no such program, or may not run it, or a signal ended it. -/
def NOT_ITS_OWN := 126

/-- Who is asked: a build of this program, with the kernel that it has, or another checker, which gets the file alone and says yes by the status 0. -/
inductive Judge where
  | kernel (program : FilePath)
  | other (program : FilePath)

def Judge.program : Judge → FilePath
  | .kernel program | .other program => program

/-- What is asked. -/
structure Question where
  file : FilePath
  /-- the module of the reader that states the theorem -/
  module : Name
  theoremName : Name
  /-- the name that the theorem has in the file -/
  provenAs : Name
  /-- what these modules hold is taken from the reader's own library -/
  known : Array Name

structure Said where
  answer : Answer
  text : String
deriving ToJson, FromJson

/-- What all of them say together. -/
inductive Outcome where
  | proven
  | refused
  | undecided
  /-- one says yes and one says no: a kernel is wrong -/
  | divided

def Outcome.status : Outcome → UInt32
  | .proven => 0
  | .refused => 1
  | .undecided => 3
  | .divided => 4

def outcomeOf (said : Array Said) : Outcome :=
  let any (answer : Answer) := said.any (·.answer == answer)
  if any .refused then if any .proven then .divided else .refused
  else if any .undecided || said.isEmpty then .undecided
  else .proven

/-- A character that moves what stands around it, or that nobody sees. -/
def misleads (c : Char) : Bool :=
  let n := c.toNat
  n < 0x20 || (0x7f ≤ n && n < 0xa0) || (0x200b ≤ n && n ≤ 0x200f) || (0x2028 ≤ n && n ≤ 0x202e) || (0x2060 ≤ n && n ≤ 0x206f) || n == 0xfeff

/-- A text on one line that says nothing but what it says: the names in it are the sender's. -/
def shown (text : String) : String :=
  let some := text.take MOST_SHOWN |>.toString
  let clear := some.foldl (init := "") fun made c => if misleads c then made ++ s!"\\u\{{String.ofList (Nat.toDigits 16 c.toNat)}}" else made.push c
  if some.length < text.length then clear ++ " …" else clear

/-! ## One kernel, in its own process -/

/-- The argument by which this program is a judge. -/
def STEP := "prove-step"

def Question.arguments (q : Question) : Array String :=
  #[q.file.toString, q.module.toString, q.theoremName.toString, q.provenAs.toString] ++ q.known.map toString

/-- Judges by the kernel of this program and leaves the answer in a file. -/
def step (answer : FilePath) (arguments : List String) : IO Unit := do
  let file :: module :: theoremName :: provenAs :: known := arguments | throw <| .userError s!"{STEP} is this program's own"
  let said : Said ← try
      let reader ← importModules #[{ module := module.toName }] {}
      match ← prove file reader theoremName.toName provenAs.toName (known.toArray.map String.toName) with
      | .ok { axioms, compared } => pure { answer := .proven, text := s!"{theoremName}, checked here by the kernel, resting on {axioms}; {compared} constants mean what they mean to the reader" }
      | .error { answer, why } => pure { answer, text := why }
    catch why => pure { answer := .undecided, text := toString why }
  IO.FS.writeFile answer (toJson { said with text := shown said.text }).compress

/-! ## All of them -/

/-- `854M` in bytes, as a Mac's `top` writes it. -/
def bytesOf? (text : String) : Option Nat := do
  let digits := (text.takeWhile Char.isDigit).toString
  let n ← digits.toNat?
  match (text.drop digits.length).toString.toList.head? with
  | some 'B' => some n
  | some 'K' => some (n * 1024)
  | some 'M' => some (n * MEGABYTE)
  | some 'G' => some (n * MEGABYTE * 1024)
  | _ => none

/-- The bytes of memory that a process has for itself, where the system says so. A Mac says at once only what is not compressed or on the disk, so
what grows fast is seen; to say all takes it a second or two (`wholly`). -/
def memoryOf (pid : UInt32) (wholly : Bool) : IO (Option Nat) := do
  let status := FilePath.mk "/proc" / toString pid / "status"
  if ← FilePath.pathExists "/proc/self/status" then
    let lines ← try IO.FS.lines status catch _ => return none
    let own := lines.filter fun l => ["RssAnon:", "RssShmem:", "VmSwap:"].any fun (kind : String) => l.startsWith kind
    return if own.isEmpty then none else some (1024 * (own.filterMap fun l => (l.splitOn " ").findSome? String.toNat?).sum)
  unless wholly do
    let said ← IO.Process.output { cmd := "/bin/ps", args := #["-o", "rss=", "-p", toString pid] }
    return said.stdout.trimAscii.toString.toNat?.map (1024 * ·)
  let said ← IO.Process.output { cmd := "/usr/bin/top", args := #["-l", "1", "-pid", toString pid, "-stats", "mem"] }
  return (said.stdout.trimAscii.toString.splitOn "\n").getLast?.bind (bytesOf? ·.trimAscii.toString)

/-- The file as it is now, for all judges alike: who sent it cannot exchange it between them. -/
def copy (from_ to : FilePath) (limits : Limits) : IO Bool := do
  unless (← from_.metadata).type matches .file do throw <| .userError s!"{from_} is no file"
  IO.FS.withFile from_ .read fun source => IO.FS.withFile to .write fun target => do
    let mut left := limits.megabytes * MEGABYTE
    repeat
      let bytes ← source.read COPIED_AT_ONCE
      if bytes.isEmpty then return true
      if left < bytes.size then return false
      left := left - bytes.size
      target.write bytes
    return true

def own : IO.Process.StdioConfig := { stdin := .piped, stdout := .null, stderr := .null }

/-- Starts a judge beside a watcher: who asks holds the watcher's input open, and once they are gone, however they ended, the watcher ends the
judge with all it has started. A judge cannot watch for that itself, for it may give no other task a turn, or be no program of ours. It takes the
place of the shell, so its number is that of the child. -/
def WATCHED := "exec 3<&0; { read -r _ <&3; kill -KILL 0; } & exec \"$@\" </dev/null 3<&-"

structure Running where
  judge : Judge
  child : IO.Process.Child own
  answer : FilePath
  said? : Option Said := none

def start (question : Question) (folder : FilePath) (place : Nat) (judge : Judge) : IO Running := do
  let answer := folder / s!"answer-{place}"
  let args := match judge with
    | .kernel _ => #[STEP, answer.toString] ++ question.arguments
    | .other _ => #[question.file.toString]
  return { judge, answer, child := ← IO.Process.spawn { own with cmd := "/bin/sh", args := #["-c", WATCHED, "sh", judge.program.toString] ++ args, setsid := true } }

/-- What a process says that has ended. -/
def Running.ended (r : Running) (status : UInt32) : IO Said := do
  match r.judge with
  | .kernel _ =>
    if status == 0 && (← r.answer.pathExists) then
      if let .ok said := Json.parse (← IO.FS.readFile r.answer) >>= fromJson? then return said
    return { answer := .undecided, text := s!"the kernel ended with status {status} and no answer: its memory or its stack may have been full" }
  | .other _ => return match status.toNat with
    | 0 => { answer := .proven, text := "the file holds" }
    | n => if n < NOT_ITS_OWN then { answer := .refused, text := s!"it ended with status {n}" }
      else { answer := .undecided, text := s!"it did not start, or was ended: status {n}" }

/-- Asks all at the same time, and stops each at its limits. -/
def ask (question : Question) (judges : Array Judge) (limits : Limits) : IO (Array Said) := do
  if (← memoryOf (← IO.Process.getPID) true).isNone then throw <| .userError "this system does not say how much memory a process has, so there is no limit to it"
  let folder ← IO.FS.createTempDir
  try
    let file := folder / "proof.ndjson"
    unless ← copy question.file file limits do
      return judges.map fun _ => { answer := .undecided, text := s!"the file is larger than the {limits.megabytes} MB of memory" }
    let begun ← IO.monoMsNow
    let mut running ← judges.mapIdxM (start { question with file } folder)
    let mut glances := 0
    while running.any (·.said?.isNone) do
      glances := glances + 1
      IO.sleep GLANCE_MILLISECONDS
      let late := limits.seconds * 1000 < (← IO.monoMsNow) - begun
      running ← running.mapM fun r => do
        if r.said?.isSome then return r
        if let some status := ← r.child.tryWait then
          -- the watcher is left, and what an other checker has started
          try r.child.kill catch _ => pure ()
          return { r with said? := some (← r.ended status) }
        let full := limits.megabytes * MEGABYTE < (← memoryOf r.child.pid (glances % GLANCES == 0)).getD 0
        unless late || full do return r
        r.child.kill
        discard r.child.wait
        return { r with said? := some { answer := .undecided, text := if late then s!"stopped after {limits.seconds} s" else s!"stopped at {limits.megabytes} MB of memory" } }
    return running.filterMap (·.said?)
  finally IO.FS.removeDirAll folder

def Answer.word : Answer → String
  | .proven => "proven"
  | .refused => "not proven"
  | .undecided => "undecided"

/-- Asks them all and says what each answers, then what this means. -/
def judge (question : Question) (judges : Array Judge) (limits : Limits) : IO UInt32 := do
  unless question.known.isEmpty do
    if let some other := judges.find? (· matches .other _) then
      throw <| .userError s!"{other.program} reads a file alone, and with --known the file is not whole"
  let said ← ask question judges limits
  for (judge, { answer, text }) in judges.zip said do IO.println s!"{Answer.word answer}: {text}{if judges.size == 1 then "" else s!" ({judge.program})"}"
  let outcome := outcomeOf said
  if judges.size != 1 then IO.println <| match outcome with
    | .proven => s!"all {judges.size} agree: proven"
    | .refused => "not proven"
    | .undecided => "undecided: not all of them came to an answer"
    | .divided => "THE CHECKERS DISAGREE, so one of them is wrong: take nothing as proven, and report this file"
  return outcome.status

end Certificates.Judges
