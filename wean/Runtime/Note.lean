import Lean.Compiler.NameMangling
import Lean.Setup

/-!
What stands where Lean would write the C of a module, and what a library of modules is: a line that says so, then for each
module its name, its initializer's name, the folder that holds its files, and what these come to, so that `lake` makes a
program anew when they change. wean's backend makes the WebAssembly from the files themselves (scripts/wasm.sh `link`),
and a program that loads a library interprets them, so no C is ever compiled.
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

/-- The folder below which a file stands by the name of its module. -/
def folderOf (module : Name) (file : FilePath) : FilePath :=
  module.components.foldl (fun place _ => place.parent.getD ".") file

/-- `file`: one of the module's files, the one with the compiled code last to be written. -/
def write (note : FilePath) (module : Name) (package? : Option PkgId) (file : FilePath) : IO Unit := do
  let content := hash (← IO.FS.readBinFile file)
  let folder ← IO.FS.realPath (folderOf module file)
  IO.FS.writeFile note ("\n".intercalate
    [firstLine, toString module, mkModuleInitializationFunctionName module package?, folder.toString, toString content, ""])

/-- The modules of a note or a library. -/
def read (file : FilePath) : IO (List Module) := do
  let refuse {α : Type} : IO α := throw (.userError s!"error loading library, {file}: no modules of Lean compiled by wean, and wean has no part in C")
  let some text := String.fromUTF8? (← IO.FS.readBinFile file) | refuse
  let first :: lines := text.splitOn "\n" | refuse
  if first != firstLine then refuse
  let some modules := modulesOf lines | refuse
  return modules
where
  modulesOf : List String → Option (List Module)
    | [] | [""] => some []
    | name :: initializer :: folder :: content :: rest =>
      return { name := name.toName, initializer, folder, content } :: (← modulesOf rest)
    | _ => none

end Note
