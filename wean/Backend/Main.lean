import wean.Backend.Emit
import wean.Backend.Head
import wean.Runtime.Note

/-!
The compiler of Lean programs to WebAssembly (`usage`). The program runs
the function, `main` if none is named. With `--whole` a program that interprets holds all of the library it may ask for,
used or not: it is larger, and interprets only what is new. The library `--foreign` has the functions of C that the packages
of the program bring. `--library` makes the program one that others can be made on, and writes its index; `--on` takes that
of the library that this program is made on, if it has a module of Lean. The modules in `--notes` must have the code
that they were noted with (Runtime/Note.lean). With `--plugin` these are what a running program loads, made on its library, or
without notes the module and all it imports that the library has not; it is said how much memory their data take. With `--counted`
a program ends where its calls go deeper than is allowed, at the same place on each machine; it is to be whole in itself. With `--wide` its
addresses have 64 bits, for which the runtime has to be compiled, else 32. With `--runtime-on`, a folder of the runtime as the library was
made with it, what goes on the library has the width of that, whatever it asks for; of a program it is said which width it has. All modules
are elaborated already: the runtime's are in the folder `--runtime`, those of the notes where these say, others in LEAN_PATH.
-/

open Lean Backend

/-- The parts of the runtime, each with the module of Lean whose functions it provides. -/
def runtimeParts : List (Name × Name) :=
  [(`wean.Runtime, `Init.Prelude), (`wean.Runtime.Terms, `Lean.Expr), (`wean.Runtime.Kernel, `Lean.Environment),
   (`wean.Runtime.Profile, `Lean.Util.Profile), (`wean.Runtime.Interpreter, `Lean.Compiler.IR.CompilerM),
   (`wean.Runtime.Shell, `Lean.Shell), (`wean.Runtime.Library, `Lean.Compiler.InitAttr),
   (`wean.Runtime.Uv.Loop, `Std.Internal.UV.Loop), (`wean.Runtime.Uv.Timer, `Std.Internal.UV.Timer),
   (`wean.Runtime.Uv.Net, `Std.Net.Addr), (`wean.Runtime.Uv.Tcp, `Std.Internal.UV.TCP), (`wean.Runtime.Uv.Udp, `Std.Internal.UV.UDP),
   (`wean.Runtime.Uv.Dns, `Std.Internal.UV.DNS), (`wean.Runtime.Uv.Interfaces, `Std.Net.Addr),
   (`wean.Runtime.Uv.Signal, `Std.Internal.UV.Signal), (`wean.Runtime.Uv.System, `Std.Internal.UV.System)]

/-- Options, attributes, built-in parsers and elaborators come from all of Lean's modules, named or not: a program that has
one of them starts them all (`emitInitFn` in lean/src/Lean/Compiler/LCNF/EmitC.lean, `lean_initialize` in
lean/src/initialize/init.cpp). -/
def allBuiltins : Name := `Lean
/-- Beneath each module that keeps such a register. Those of Lean's modules without it, `Lean.Data.KVMap` or `Lean.Data.Json.Basic`, are
like anyone's to a program that is whole in itself; one that can be made on Lean's library is, for any module of Lean's. -/
def registering : Name := `Lean.ImportingFlag

/-- The module and all that it brings with it, added to those known; `starts`: only what starts with it. -/
partial def withImports (folders : Folders) (known : NameSet) (module : Name) (starts := false) : IO NameSet := do
  if known.contains module then return known
  let imports := (← headOf (← folders.fileOf module)).imports.filter fun (_, isMeta) => !(starts && isMeta)
  imports.foldlM (fun known (name, _) => withImports folders known name starts) (known.insert module)

/-- An option `--<name>=<value>`. -/
def valueOf? (options : List String) (name : String) : Option String :=
  (options.find? (·.startsWith name)).map fun option => (option.drop name.length).toString

def wholeOption : String := "--whole"
def foreignOption : String := "--foreign="
def libraryOption : String := "--library="
def onOption : String := "--on="
def notesOption : String := "--notes="
def runtimeOption : String := "--runtime="
def runtimeOnOption : String := "--runtime-on="
def pluginOption : String := "--plugin"
def wideOption : String := "--wide"
def countedOption : String := "--counted"
def usage : String :=
  "usage: backend [--whole] [--plugin] [--wide] [--counted] [--foreign=<library>] [--library=<index>] [--on=<index>] [--notes=<file>] [--runtime=<folder>] [--runtime-on=<folder>] <Module> <program.wasm> [<function>]"

def main (arguments : List String) : IO UInt32 := do
  let (options, words) := arguments.partition (·.startsWith "--")
  let isLibrary := valueOf? options libraryOption
  unless options.all fun option => [wholeOption, pluginOption, wideOption, countedOption].contains option || [foreignOption, libraryOption, onOption, notesOption, runtimeOption, runtimeOnOption].any (option.startsWith ·) do
    IO.eprintln usage; return 2
  let target :: output :: named := words | IO.eprintln usage; return 2
  let main ← match named with
    | [] => pure `main
    | [name] => pure name.toName
    | _ => IO.eprintln usage; return 2
  let noted ← (valueOf? options notesOption).elim (pure []) fun notes => return (← Note.read notes).modules
  for module in noted do
    module.check
    if ownRoot.isPrefixOf module.name then
      throw <| .userError s!"{module.name}: modules whose names begin with {ownRoot} are wean's own"
  let folders := { noted := noted.foldl (fun map module => map.insert module.name module.folder) {}, runtime := (valueOf? options runtimeOption).map .mk }
  let isPlugin := options.contains pluginOption
  initSearchPath (← findSysroot)
  let target := target.toName
  let present ← (if isPlugin && !noted.isEmpty then noted.map (·.name) else [target]).foldlM (withImports folders) {}
  -- the code for the compiler alone is there too, for a program may be such code itself. What a plugin comes into holds all
  let library? := valueOf? options onOption
  let holdsAll := isPlugin || present.contains registering || library?.isSome && present.any (allBuiltins.isPrefixOf ·)
  let library ← if holdsAll then library?.mapM (Library.read ·) else pure none
  let asked : Width := if options.contains wideOption then .wide else .narrow
  let ofLibrary? := library.bind fun library => (valueOf? options runtimeOnOption).map fun runtime => (library.width, runtime)
  let (width, folders) := ofLibrary?.elim (asked, folders) fun (width, runtime) => (width, { folders with runtime := some runtime })
  let targets := if !isPlugin then [target] else if !noted.isEmpty then noted.map (·.name) else
    present.toList.filter fun module => library.all (·.modules.find? (hash module) |>.isNone)
  -- of a module, a program starts what it does itself, not what it does for the compiler, unless it is code for the compiler
  let isModule := !isPlugin && (← headOf (← folders.fileOf target)).isModule
  let needed ← targets.foldlM (init := {}) fun known target => do
    withImports folders known target (starts := isModule)
  let imported ← if holdsAll then withImports folders needed allBuiltins else pure needed
  let parts := (runtimeParts.filter fun (_, provided) => imported.contains provided || present.contains provided).map (·.1)
  let modules := targets ++ (if holdsAll then [allBuiltins] else []) ++ parts
  let started ← parts.foldlM (withImports folders) imported
  let present := started ++ present
  let names ← importedNames folders modules.toArray (targets.toArray ++ (targets.foldl (·.erase ·) present).toArray)
  let main := (names.env.getModuleIdx? target).elim main (names.meant · main)
  let provided ← if isLibrary.isSome then withImports folders {} allBuiltins else pure imported
  -- what else the command has, programs may have themselves under the same names
  let shown ← parts.foldlM (withImports folders) provided
  let _ : Target := { width }
  let { module, missing, index, dataSize } ← moduleOf names provided main
    { whole := options.contains wholeOption, unstarted := present.filter (!started.contains ·)
      splitsPhases := isModule && (!holdsAll || library.isSome)
      foreign := valueOf? options foreignOption, library, counted := options.contains countedOption
      kind := if isPlugin then .plugin (.ofList targets) else if isLibrary.isSome then .library shown else .program }
  IO.FS.writeBinFile output module.bytes
  if let some file := isLibrary then IO.FS.writeBinFile file index
  if isPlugin then IO.println dataSize else IO.println width
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
