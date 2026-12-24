import Backend.Emit
import Runtime.Note

/-!
The compiler of Lean programs to WebAssembly (`usage`). The program runs
the function, `main` if none is named. With `--whole` a program that interprets holds all of the library it may ask for,
used or not: it is larger, and interprets only what is new. The library `--foreign` has the functions of C that the packages
of the program bring. `--library` makes the program one that others can be made on, and writes its index; `--on` takes that
of the library that this program is made on, if it has a module of Lean. The modules in `--notes` must have the code
that they were noted with (Runtime/Note.lean). With `--plugin` these are what a running program loads, made on its library, or
without notes the module and all it imports that the library has not; it is said how much memory their data take. The module and the runtime are found in LEAN_PATH, already elaborated.
-/

open Lean Backend

/-- The parts of the runtime, each with the module of Lean whose functions it provides. -/
def runtimeParts : List (Name × Name) :=
  [(`Runtime, `Init.Prelude), (`Runtime.Terms, `Lean.Expr), (`Runtime.Kernel, `Lean.Environment),
   (`Runtime.Profile, `Lean.Util.Profile), (`Runtime.Interpreter, `Lean.Compiler.IR.CompilerM),
   (`Runtime.Shell, `Lean.Shell), (`Runtime.Library, `Lean.Compiler.InitAttr),
   (`Runtime.Uv.Loop, `Std.Internal.UV.Loop), (`Runtime.Uv.Timer, `Std.Internal.UV.Timer),
   (`Runtime.Uv.Net, `Std.Net.Addr), (`Runtime.Uv.Tcp, `Std.Internal.UV.TCP), (`Runtime.Uv.Udp, `Std.Internal.UV.UDP),
   (`Runtime.Uv.Dns, `Std.Internal.UV.DNS), (`Runtime.Uv.Interfaces, `Std.Net.Addr),
   (`Runtime.Uv.Signal, `Std.Internal.UV.Signal), (`Runtime.Uv.System, `Std.Internal.UV.System)]

/-- Options, attributes, built-in parsers and elaborators come from all of Lean's modules, named or not: a program that has
one of them starts them all (`emitInitFn` in lean/src/Lean/Compiler/LCNF/EmitC.lean, `lean_initialize` in
lean/src/initialize/init.cpp). -/
def allBuiltins : Name := `Lean

/-- The name in memory of its own. -/
def ownName : Name → Name
  | .anonymous => .anonymous
  | .str front part => .str (ownName front) (.fromUTF8! part.toUTF8)
  | .num front part => .num (ownName front) part

/-- What a module's file says of it. -/
structure Head where
  /-- Whether it tells what it imports for the compiler alone. -/
  isModule : Bool
  /-- Each with whether it is for the compiler alone. -/
  imports : Array (Name × Bool)

/-- The head, and the file's memory. Not inlined, and the list is a new one even when it is
empty: when this returns, nothing refers to that memory any more, so that it can be given back. -/
@[noinline] def headAndRegion (module : Name) : IO (Head × CompactedRegion) := do
  let (data, region) ← readModuleData (← findOLean module)
  let imports ← data.imports.foldlM (init := #[]) fun list entry => return list.push (ownName entry.module, entry.isMeta)
  return ({ isModule := data.isModule, imports }, region)

unsafe def headFreed (module : Name) : IO Head := do
  let (head, region) ← headAndRegion module
  region.free
  return head
@[implemented_by headFreed]
def headOf (module : Name) : IO Head := return (← headAndRegion module).1

/-- The module and all that it brings with it, added to those known; `starts`: only what starts with it. -/
partial def withImports (known : NameSet) (module : Name) (starts := false) : IO NameSet := do
  if known.contains module then return known
  let imports := (← headOf module).imports.filter fun (_, isMeta) => !(starts && isMeta)
  imports.foldlM (fun known (name, _) => withImports known name starts) (known.insert module)

/-- An option `--<name>=<value>`. -/
def valueOf? (options : List String) (name : String) : Option String :=
  (options.find? (·.startsWith name)).map fun option => (option.drop name.length).toString

def wholeOption : String := "--whole"
def foreignOption : String := "--foreign="
def libraryOption : String := "--library="
def onOption : String := "--on="
def notesOption : String := "--notes="
def pluginOption : String := "--plugin"
def usage : String :=
  "usage: backend [--whole] [--plugin] [--foreign=<library>] [--library=<index>] [--on=<index>] [--notes=<file>] <Module> <program.wasm> [<function>]"

def main (arguments : List String) : IO UInt32 := do
  let (options, words) := arguments.partition (·.startsWith "--")
  let isLibrary := valueOf? options libraryOption
  unless options.all fun option => [wholeOption, pluginOption].contains option || [foreignOption, libraryOption, onOption, notesOption].any (option.startsWith ·) do
    IO.eprintln usage; return 2
  let target :: output :: named := words | IO.eprintln usage; return 2
  let main ← match named with
    | [] => pure `main
    | [name] => pure name.toName
    | _ => IO.eprintln usage; return 2
  let noted ← (valueOf? options notesOption).elim (pure []) fun notes => return (← Note.read notes).modules
  noted.forM (·.check)
  let isPlugin := options.contains pluginOption
  initSearchPath (← findSysroot)
  let target := target.toName
  let present ← (if isPlugin && !noted.isEmpty then noted.map (·.name) else [target]).foldlM withImports {}
  -- the code for the compiler alone is there too, for a program may be such code itself. What a plugin comes into holds all
  let holdsAll := isPlugin || present.any (allBuiltins.isPrefixOf ·)
  let library ← if holdsAll then (valueOf? options onOption).mapM (Library.read ·) else pure none
  let targets := if !isPlugin then [target] else if !noted.isEmpty then noted.map (·.name) else
    present.toList.filter fun module => library.all (·.modules.find? (hash module) |>.isNone)
  let asked ← targets.foldlM (init := {}) fun known target => do
    withImports known target (starts := !isPlugin && (← headOf target).isModule)
  let imported ← if holdsAll then withImports asked allBuiltins else pure asked
  let parts := (runtimeParts.filter fun (_, provided) => imported.contains provided || present.contains provided).map (·.1)
  let modules := targets ++ (if holdsAll then [allBuiltins] else []) ++ parts
  let started ← parts.foldlM withImports imported
  let present := started ++ present
  let names ← importedNames modules.toArray do return targets.toArray ++ (targets.foldl (·.erase ·) present).toArray
  let main := (names.env.getModuleIdx? target).elim main (names.meant · main)
  -- a file that the command reads may give a name of wean's own to something else
  let provided ← if isLibrary.isSome then withImports {} allBuiltins else pure (imported.erase target)
  let { module, missing, index, dataSize } ← moduleOf names provided main
    { whole := options.contains wholeOption, unstarted := present.filter (!started.contains ·)
      foreign := valueOf? options foreignOption, library
      kind := if isPlugin then .plugin (.ofList targets) else if isLibrary.isSome then .library else .program }
  IO.FS.writeBinFile output module.bytes
  if let some file := isLibrary then IO.FS.writeBinFile file index
  if isPlugin then IO.println dataSize
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
