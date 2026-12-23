import Lean.Compiler.NameMangling
import Lean.Setup
import Lean.Util.Path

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

/-- The files with what is compiled of a module: its own, and that of its code if the module has one apart. -/
def filesOf (folder : FilePath) (module : Name) : IO (List FilePath) := do
  let code := modToFilePath folder module "ir"
  return modToFilePath folder module "olean" :: (if ← code.pathExists then [code] else [])

def contentOf (files : List FilePath) : IO String := do
  return toString (← files.foldlM (init := 7) fun mark file => return mixHash mark (hash (← IO.FS.readBinFile file)))

/-- Fails unless the module's files are those that the note was written for. -/
def Module.check (module : Module) : IO Unit := do
  let files ← filesOf module.folder module.name
  for file in files do
    unless ← file.pathExists do throw (.userError s!"{file} is gone")
  unless (← contentOf files) == module.content do
    throw (.userError s!"{", ".intercalate (files.map (·.toString))}: not what the program was made of")

structure Library where
  modules : List Module := []
  /-- Libraries of C. -/
  foreign : List FilePath := []

/-- The folder below which a file stands by the name of its module. -/
def folderOf (module : Name) (file : FilePath) : FilePath :=
  module.components.foldl (fun place _ => place.parent.getD ".") file

/-- `file`: one of the module's files; all are written. -/
def write (note : FilePath) (module : Name) (package? : Option PkgId) (file : FilePath) : IO Unit := do
  let folder ← IO.FS.realPath (folderOf module file)
  let content ← contentOf (← filesOf folder module)
  IO.FS.writeFile note ("\n".intercalate
    [firstLine, "\t".intercalate ["module", toString module, mkModuleInitializationFunctionName module package?,
      folder.toString, content], ""])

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
