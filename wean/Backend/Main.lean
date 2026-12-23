import Backend.Emit

/-!
The compiler of Lean programs to WebAssembly: `backend [--whole] [--foreign=<library>] <Module> <program.wasm> [<function>]`. The program runs
the function, `main` if none is named. With `--whole` a program that interprets holds all of the library it may ask for,
used or not: it is larger, and interprets only what is new. The library `--foreign` has the functions of C that the packages
of the program bring. The module and the runtime are found
in LEAN_PATH, already elaborated.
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

/-- What an environment holds of built-in parsers, elaborators and attributes comes from all of Lean's modules, named or
not: Lean's own programs start them all (`lean_initialize`, lean/src/initialize/init.cpp). -/
def holdsBuiltins : Name := `Lean.Environment
def allBuiltins : Name := `Lean

/-- The name in memory of its own. -/
def ownName : Name → Name
  | .anonymous => .anonymous
  | .str front part => .str (ownName front) (.fromUTF8! part.toUTF8)
  | .num front part => .num (ownName front) part

/-- What a module's file says it imports, and the file's memory. Not inlined, and the list is a new one even when it is
empty: when this returns, nothing refers to that memory any more, so that it can be given back. -/
@[noinline] def importsAndRegion (module : Name) : IO (Array Name × CompactedRegion) := do
  let (data, region) ← readModuleData (← findOLean module)
  return (← data.imports.foldlM (init := #[]) fun list entry => return list.push (ownName entry.module), region)

unsafe def importsFreed (module : Name) : IO (Array Name) := do
  let (imports, region) ← importsAndRegion module
  region.free
  return imports
@[implemented_by importsFreed]
def importsOf (module : Name) : IO (Array Name) := return (← importsAndRegion module).1

/-- The module and all that it brings with it, added to those known. -/
partial def withImports (known : NameSet) (module : Name) : IO NameSet := do
  if known.contains module then return known
  (← importsOf module).foldlM withImports (known.insert module)

def wholeOption : String := "--whole"
def foreignOption : String := "--foreign="
def usage : String := "usage: backend [--whole] [--foreign=<library>] <Module> <program.wasm> [<function>]"

def main (arguments : List String) : IO UInt32 := do
  let (options, words) := arguments.partition (·.startsWith "--")
  let whole := options.contains wholeOption
  let foreign := (options.find? (·.startsWith foreignOption)).map fun option => (option.drop foreignOption.length).toString
  unless options.all fun option => option == wholeOption || option.startsWith foreignOption do IO.eprintln usage; return 2
  let target :: output :: named := words | IO.eprintln usage; return 2
  let main ← match named with
    | [] => pure `main
    | [name] => pure name.toName
    | _ => IO.eprintln usage; return 2
  initSearchPath (← findSysroot)
  let target := target.toName
  let asked ← withImports {} target
  let holdsAll := asked.contains holdsBuiltins
  let imported ← if holdsAll then withImports asked allBuiltins else pure asked
  let parts := (runtimeParts.filter fun (_, provided) => imported.contains provided).map (·.1)
  let modules := target :: (if holdsAll then [allBuiltins] else []) ++ parts
  let names ← importedNames modules.toArray do
    return #[target] ++ ((← parts.foldlM withImports imported).erase target).toArray
  let main := (names.env.getModuleIdx? target).elim main (names.meant · main)
  let (module, missing) ← moduleOf names (imported.erase target) main whole foreign
  IO.FS.writeBinFile output module.bytes
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
