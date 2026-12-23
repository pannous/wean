import Certificates.Library
import Certificates.Search
/-! certificates: the theorems of compiled modules as records, an index of them, and the search in it. -/
open Lean Certificates

def USAGE := "certificates write <folder> --checker <name> [--part <n>/<parts>] [--of <module>]… <module>…   records of the modules, checked by the kernel
certificates index <index> <folder>…            one index over the records; every import has to be checked too, and be the same module
certificates report <folder>…                   the counts of records of some modules, and why theorems have none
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

def run : List String → IO UInt32
  | "write" :: folder :: arguments => do
    let (checkers, arguments) ← IO.ofExcept (options "--checker" arguments)
    let (parts, arguments) ← IO.ofExcept (options "--part" arguments)
    let (of, roots) ← IO.ofExcept (options "--of" arguments)
    let #[checker] := checkers | throw <| .userError "one --checker names who checks"
    let (part, parts) ← IO.ofExcept (partOf (parts.back?.getD "1/1"))
    initSearchPath (← findSysroot)
    Library.run folder { name := checker } (roots.toArray.map String.toName) (of.map String.toName) part parts
    return 0
  | "index" :: index :: folders => do Search.make index folders; return 0
  | "report" :: folders => do Search.report (← Search.readFolders folders).2; return 0
  | ["count", index] => do Search.count index; return 0
  | "find" :: index :: arguments => do
    let (imports, arguments) ← IO.ofExcept (options "--import" arguments)
    let (theorems, words) ← IO.ofExcept (options "--theorem" arguments)
    initSearchPath (← findSysroot)
    Search.find index (imports.map String.toName) (theorems.map String.toName) (" ".intercalate words)
  | _ => do IO.eprintln USAGE; return 2

def main (arguments : List String) : IO UInt32 := do
  try run arguments catch e => IO.eprintln s!"certificates: {e}"; return 2
