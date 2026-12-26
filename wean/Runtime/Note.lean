import Lean.Compiler.NameMangling
import Lean.Setup
import Lean.Util.Path

/-!
What stands where Lean would write the C of a module, and what a library of modules is: a line that says so, then a row for
each module: its name, its initializer's name, the folder that holds its files, and what these come to, so that `lake`
makes a program anew when they change. wean's backend makes the WebAssembly from the files themselves (scripts/wasm.sh
`link`), so no C is ever written. In a library of modules the code stands behind the rows, for the programs that load it. The C that a package brings is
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

/-- The compiled modules of a library: where they begin in the file, and how much memory their data take. -/
structure Code where
  begins : Nat
  dataBytes : Nat

/-- What a library with a module's code shows it as, for those that are made with it: another state of the module is another name. -/
def markOf (module : Name) (fingerprint : UInt64) : String := s!"{module}@{fingerprint}"
def moduleOfMark (mark : String) : Name := ("@".intercalate (mark.splitOn "@").dropLast).toName

structure Library where
  modules : List Module := []
  /-- Libraries of C. -/
  foreign : List FilePath := []
  code : Option Code := none
  /-- How wide the addresses of the code are (`Backend.Width`); a library that does not say so has narrow ones. -/
  width : String := "narrow"

/-- The folder below which a file stands by the name of its module. -/
def folderOf (module : Name) (file : FilePath) : FilePath :=
  module.components.foldl (fun place _ => place.parent.getD ".") file

/-- `file`: one of the module's files; all are written. `folders`: where the backend finds what the module imports. -/
def write (note : FilePath) (module : Name) (package? : Option PkgId) (file : FilePath) (folders : List FilePath) : IO Unit := do
  let folder ← IO.FS.realPath (folderOf module file)
  let content ← contentOf (← filesOf folder module)
  let rows := ["module", toString module, mkModuleInitializationFunctionName module package?, folder.toString, content] ::
    folders.map fun folder => ["folder", folder.toString]
  IO.FS.writeFile note ("\n".intercalate (firstLine :: rows.map ("\t".intercalate ·) ++ [""]))

/-- Where `lake` keeps the compiled files of modules, seen from the folder of their C (lean/src/lake/Lake/Config/Defaults.lean). -/
def compiledBesideC : FilePath := ".." / "lib" / "lean"

/-- The note in the place of C that Lean wrote, from the module's compiled files; `setup` is what `lake` told Lean of the module. -/
def writeForC (note : FilePath) (setup : ModuleSetup) (c : FilePath) : IO Unit := do
  let compiled := modToFilePath (folderOf setup.name c / compiledBesideC) setup.name "olean"
  unless ← compiled.pathExists do
    throw (.userError s!"{c} is C that Lean wrote for {setup.name}, and wean needs the compiled module: there is no {compiled}")
  let folders := setup.importArts.foldl (init := []) fun folders name files =>
    files.olean?.elim folders fun file => folders.insert (folderOf name file)
  write note setup.name setup.package? compiled folders

/-- What a note or a library of modules holds; a file that is neither is a library of C. -/
partial def read (file : FilePath) : IO Library := do
  let handle ← IO.FS.Handle.mk file .read
  let start := (firstLine ++ "\n").toUTF8
  if (← handle.read start.size.toUSize) != start then return { foreign := [file] }
  rowsFrom handle start.size
where
  rowsFrom (handle : IO.FS.Handle) (place : Nat) : IO Library := do
    let line ← handle.getLine
    let next := place + line.utf8ByteSize
    let row := line.dropEndWhile (· == '\n') |>.toString
    match row.splitOn "\t" with
    | [""] => return {}
    | ["module", name, initializer, folder, content] =>
      let library ← rowsFrom handle next
      return { library with modules := { name := name.toName, initializer, folder, content } :: library.modules }
    | ["folder", _] => rowsFrom handle next
    | ["width", width] =>
      let library ← rowsFrom handle next
      return { library with width }
    | ["foreign", path, _] =>
      let library ← rowsFrom handle next
      return { library with foreign := path :: library.foreign }
    | ["compiled", dataBytes] =>
      let some dataBytes := dataBytes.toNat? | refuse row
      return { code := some { begins := next, dataBytes } }
    | _ => refuse row
  refuse (row : String) : IO Library :=
    throw (.userError s!"error loading library, {file}: '{row}' is no row of a library of wean's")

end Note
