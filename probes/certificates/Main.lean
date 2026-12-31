import Certificates.Library
import Certificates.Search
import Certificates.Bare
import Certificates.Judges
/-! certificates: the theorems of compiled modules as records, an index of them, and the search in it. -/
open Lean Certificates

def USAGE := "certificates write <folder> --checker <name> [--runs <file>]… [--part <n>/<parts>] [--of <module>]…
                   [--without <module>]… <module>…
                                                records of the modules, checked by the kernel. `--runs` before each file that this program
                                                consists of: records hold their sha256, and there are none if one changes meanwhile
                                                They need a survey of all modules, <folder>.survey, which is made first if it is not there:
certificates survey <folder> --checker <name> [--runs <file>]… <module>…
                                                it alone, before several parts are written at the same time
certificates index <index> <folder>…            one index over the records, with one entry for what several checkers say alike; exit 1 if
                                                they are not at one. Every import has to be checked too, and be the same module
certificates bare <folder> [--certificates <file>]… [--own-certificates <file>]… [--benevolent] [--of <module>]… <module>…
                                                the modules once more, each proof that has a certificate replaced by it: less to hold in
                                                memory. `--of`: only those whose names begin so are written; the others stay where they are
certificates seal <file> --theorem <name> [--known <module>]… <module>
                                                the theorem with its proof and all it rests on, as text: who reads it need trust nobody.
                                                `--known`: what this module has, with its imports, is left out, for the reader has it too
certificates state <file> --theorem <name> [--proven-as <name>] <module>
                                                the theorem without its proof, as text, with all that it means: what `kernel --proves`
                                                compares a sealed file with. `--proven-as`: the name that the theorem has there
certificates prove <file> --theorem <name> [--proven-as <name>] [--known <module>]… [--kernel <program>]… [--also <checker>]…
                   [--seconds <n>] [--megabytes <n>] <module>
                                                whether the file proves the theorem that the reader's own module states, with `sorry` for one.
                                                Exit 0 only if so, 1 if not, 3 if a limit was reached, 4 if the checkers do not agree.
                                                This program's kernel is asked, and at the same time those of other builds of it (`--kernel`)
                                                and checkers that take the file alone and end with 0 if it holds (`--also`).
                                                `--proven-as`: the name that the theorem has in the file. `--known`: the reader's own library
                                                is trusted for what that module has, if the file leaves it out.
                                                Limits are for each process: 600 seconds and 4096 megabytes unless others are said
certificates report <folder>…                   the counts of records of some modules, and why theorems have none
certificates compare <folder>…                  the counts of each checker, and where they are not at one: then exit 1
certificates count <index>                      how many statements, names and axioms
certificates find <index> [--import <module>]… (--theorem <name> | <statement>)   whether it is proven already, and where"

/-- What stands behind `--word`, wherever it is, and the other arguments. -/
def options (word : String) : List String → Except String (Array String × List String)
  | [] => .ok (#[], [])
  | first :: rest =>
    if first == word then match rest with
      | value :: rest => return let (values, others) := ← options word rest; (#[value] ++ values, others)
      | [] => throw s!"{word} needs a value"
    else return let (values, others) := ← options word rest; (values, first :: others)

def partOf (text : String) : Except String (Nat × Nat) := match (text.splitOn "/").map String.toNat? with
  | [some part, some parts] => if 0 < part && part ≤ parts then return (part, parts) else throw s!"{text} is no part"
  | _ => throw s!"{text} is no part"

/-- Who checks, by which files, and the other arguments. -/
def checkerOf (arguments : List String) : IO (Running × List String) := do
  let (checkers, arguments) ← IO.ofExcept (options "--checker" arguments)
  let (files, arguments) ← IO.ofExcept (options "--runs" arguments)
  let #[checker] := checkers | throw <| .userError "one --checker names who checks"
  initSearchPath (← findSysroot)
  return (← Running.start checker (files.map .mk), arguments)

def run : List String → IO UInt32
  | "survey" :: folder :: arguments => do
    let (running, roots) ← checkerOf arguments
    discard <| Library.Survey.make (Library.surveyOf folder) running.checker (roots.toArray.map String.toName)
    return 0
  | "write" :: folder :: arguments => do
    let (running, arguments) ← checkerOf arguments
    let (parts, arguments) ← IO.ofExcept (options "--part" arguments)
    let (of, roots) ← IO.ofExcept (options "--of" arguments)
    let (without, roots) ← IO.ofExcept (options "--without" roots)
    let (part, parts) ← IO.ofExcept (partOf (parts.back?.getD "1/1"))
    Library.run folder running (roots.toArray.map String.toName) (of.map String.toName) (without.map String.toName) part parts
    return 0
  | "index" :: index :: folders => return if ← Search.make index folders then 0 else 1
  | "report" :: folders => do Search.report (← Search.readFolders folders).2; return 0
  | "compare" :: folders => do
    let (records, summaries) ← Search.readFolders folders
    return if ← Search.compare summaries (Search.joined records summaries).2 then 0 else 1
  | ["count", index] => do Search.count index; return 0
  | "find" :: index :: arguments => do
    let (imports, arguments) ← IO.ofExcept (options "--import" arguments)
    let (theorems, words) ← IO.ofExcept (options "--theorem" arguments)
    initSearchPath (← findSysroot)
    Search.find index (imports.map String.toName) (theorems.map String.toName) (" ".intercalate words)
  | "bare" :: folder :: arguments => do
    let benevolent := arguments.contains "--benevolent"
    let (certificates, arguments) ← IO.ofExcept (options "--certificates" (arguments.filter (· != "--benevolent")))
    let (ownCertificates, arguments) ← IO.ofExcept (options "--own-certificates" arguments)
    let (of, roots) ← IO.ofExcept (options "--of" arguments)
    if roots.isEmpty || certificates.isEmpty && ownCertificates.isEmpty then return ← usage
    initSearchPath (← findSysroot)
    let program ← IO.appPath
    Bare.make { folder, certificates, ownCertificates, benevolent, of := of.map String.toName } (← Running.start "bare" #[program]) (roots.toArray.map String.toName)
    return 0
  | "seal" :: file :: arguments => do
    let (known, arguments) ← IO.ofExcept (options "--known" arguments)
    let (module, theoremName) ← theoremOf arguments
    initSearchPath (← findSysroot)
    let env ← importModules #[{ module }] {}
    IO.println s!"{theoremName} with {← Proof.writeTheorem file env theoremName (known.map String.toName)} constants"
    return 0
  | "state" :: file :: arguments => do
    let (provenAs, arguments) ← IO.ofExcept (options "--proven-as" arguments)
    let (module, theoremName) ← theoremOf arguments
    initSearchPath (← findSysroot)
    let env ← importModules #[{ module }] {}
    IO.println s!"{theoremName} means what {← Proof.writeStatement file env theoremName (nameOr theoremName provenAs)} constants say"
    return 0
  | "prove" :: file :: arguments => do
    let (known, arguments) ← IO.ofExcept (options "--known" arguments)
    let (kernels, arguments) ← IO.ofExcept (options "--kernel" arguments)
    let (others, arguments) ← IO.ofExcept (options "--also" arguments)
    let (provenAs, arguments) ← IO.ofExcept (options "--proven-as" arguments)
    let standard : Judges.Limits := {}
    let (seconds, arguments) ← numberOf "--seconds" standard.seconds arguments
    let (megabytes, arguments) ← numberOf "--megabytes" standard.megabytes arguments
    let (module, theoremName) ← theoremOf arguments
    -- each judge needs Lean's library: that it is lacking is said here, not by a judge that ends
    discard findSysroot
    let judges := (#[← IO.appPath] ++ kernels.map System.FilePath.mk).map Judges.Judge.kernel ++ others.map fun program => Judges.Judge.other (.mk program)
    Judges.judge { file, module, theoremName, provenAs := nameOr theoremName provenAs, known := known.map String.toName } judges { seconds, megabytes }
  | [word, work] => do
    unless word == Bare.STEP do return ← usage
    Bare.step work
    return 0
  | word :: folder :: stamp :: roots => do
    unless [Library.Survey.STEP, Judges.STEP].contains word do return ← usage
    initSearchPath (← findSysroot)
    if word == Judges.STEP then
      Judges.step folder (stamp :: roots)
      return 0
    Library.Survey.step folder stamp (roots.toArray.map String.toName)
    return 0
  | _ => usage
where
  nameOr (standard : Name) (names : Array String) : Name := (names.back?.map String.toName).getD standard
  theoremOf (arguments : List String) : IO (Name × Name) := do
    let (names, modules) ← IO.ofExcept (options "--theorem" arguments)
    let (#[name], [module]) := (names, modules) | throw <| .userError "one --theorem and one module are needed"
    return (module.toName, name.toName)
  numberOf (word : String) (standard : Nat) (arguments : List String) : IO (Nat × List String) := do
    let (values, arguments) ← IO.ofExcept (options word arguments)
    let some value := values.back? | return (standard, arguments)
    let some n := value.toNat? | throw <| .userError s!"{word} needs a number, not {value}"
    return (n, arguments)
  usage : IO UInt32 := do IO.eprintln USAGE; return 2

def main (arguments : List String) : IO UInt32 := do
  try run arguments catch e => IO.eprintln s!"certificates: {e}"; return 2
