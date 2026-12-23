import Lean.Compiler.NameMangling
import Lean.Setup

/-!
What stands where Lean would write the C of a module, and what a library of modules is: a line that says so, then a row for
each module: its name, its initializer's name, the folder that holds its files, and what these come to, so that `lake`
makes a program anew when they change. wean's backend makes the WebAssembly from the files themselves (scripts/wasm.sh
`link`), and a program that loads a library interprets them, so no C is ever written. The C that a package brings is
compiled by its own build; a library of modules names in a row of its own the library that holds it, and its content.
-/

namespace Note
open Lean System

def firstLine : String := "wean: a module of Lean"

structure Module where
  name : Name
  /-- What Lean calls the function that initializes the module. -/
  initializer : String
  folder : FilePath
  content : String
  deriving Inhabited

structure Library where
  modules : List Module := []
  /-- Libraries of C. -/
  foreign : List FilePath := []

/-- The folder below which a file stands by the name of its module. -/
def folderOf (module : Name) (file : FilePath) : FilePath :=
  module.components.foldl (fun place _ => place.parent.getD ".") file

/-- `file`: one of the module's files, the one with the compiled code last to be written. -/
def write (note : FilePath) (module : Name) (package? : Option PkgId) (file : FilePath) : IO Unit := do
  let content := hash (← IO.FS.readBinFile file)
  let folder ← IO.FS.realPath (folderOf module file)
  IO.FS.writeFile note ("\n".intercalate
    [firstLine, "\t".intercalate ["module", toString module, mkModuleInitializationFunctionName module package?,
      folder.toString, toString content], ""])

/-- What a note or a library of modules holds; a file that is neither is a library of C. -/
def read (file : FilePath) : IO Library := do
  let some text := String.fromUTF8? (← IO.FS.readBinFile file) | return { foreign := [file] }
  let first :: rows := text.splitOn "\n" | return { foreign := [file] }
  if first != firstLine then return { foreign := [file] }
  rows.foldrM (init := {}) fun row library =>
    match row.splitOn "\t" with
    | [""] => return library
    | ["module", name, initializer, folder, content] =>
      return { library with modules := { name := name.toName, initializer, folder, content } :: library.modules }
    | ["foreign", path, _] => return { library with foreign := path :: library.foreign }
    | _ => throw (.userError s!"error loading library, {file}: '{row}' is no row of a library of wean's")

end Note
