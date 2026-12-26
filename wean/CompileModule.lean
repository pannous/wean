import LeanIR
import wean.Runtime.Note

/-!
The command `leanir`, which compiles what `lean` has put off (`lean/src/LeanIR.lean`), with the note of wean in the place
of C. With `--note` it writes only that, for C that Lean wrote before: `leanir --note <setup.json> <file.c> <note>`.
-/

/-- Lean's own program takes its file for C from the third word. -/
def nowhere : String := "/dev/null"

def noteOption : String := "--note"

namespace CompileModule
def main (arguments : List String) : IO UInt32 := do
  if let [option, setup, c, note] := arguments then
    if option == noteOption then
      Note.writeForC note (← Lean.ModuleSetup.load setup) c
      return 0
  let setup :: code :: note :: options := arguments | _root_.main arguments
  let result ← _root_.main (setup :: code :: nowhere :: options)
  if result == 0 then
    let setup ← Lean.ModuleSetup.load setup
    Note.write note setup.name setup.package? code (← Lean.searchPathRef.get)
  return result
end CompileModule
