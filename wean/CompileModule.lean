import LeanIR
import wean.Runtime.Note

/-!
The command `leanir`, which compiles what `lean` has put off (`lean/src/LeanIR.lean`), with the note of wean in the place
of C.
-/

/-- Lean's own program takes its file for C from the third word. -/
def nowhere : String := "/dev/null"

namespace CompileModule
def main (arguments : List String) : IO UInt32 := do
  let setup :: code :: note :: options := arguments | _root_.main arguments
  let result ← _root_.main (setup :: code :: nowhere :: options)
  if result == 0 then
    let setup ← Lean.ModuleSetup.load setup
    Note.write note setup.name setup.package? code
  return result
end CompileModule
