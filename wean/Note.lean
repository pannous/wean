import Lean.Setup
import Lean.Util.Path

/-!
What stands where Lean would write the C of a module: the module's name, the folder that holds its files, and what these
come to, so that `lake` makes a program anew when they change. wean's backend makes the WebAssembly from the files
themselves (scripts/wasm.sh `link`), so no C is ever compiled.
-/

namespace Note
open Lean System

def firstLine : String := "wean: a module of Lean"

/-- The folder below which a file stands by the name of its module. -/
def folderOf (module : Name) (file : FilePath) : FilePath :=
  module.components.foldl (fun place _ => place.parent.getD ".") file

/-- `file`: one of the module's files, the one with the compiled code last to be written. -/
def write (note : FilePath) (module : Name) (file : FilePath) : IO Unit := do
  let content := hash (← IO.FS.readBinFile file)
  IO.FS.writeFile note ("\n".intercalate [firstLine, toString module, (← IO.FS.realPath (folderOf module file)).toString, toString content, ""])

end Note
