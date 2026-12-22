import Backend.Emit

/-!
The compiler of Lean programs to WebAssembly: `backend <Module> <program.wasm> [<function>]`. The program runs the
function, `main` if none is named. The module and the runtime are found
in LEAN_PATH, already elaborated.
-/

open Lean Backend

/-- The parts of the runtime, each with the module of Lean whose functions it provides. -/
def runtimeParts : List (Name × Name) :=
  [(`Runtime, `Init.Prelude), (`Runtime.Terms, `Lean.Expr), (`Runtime.Kernel, `Lean.Environment),
   (`Runtime.Interpreter, `Lean.Compiler.IR.CompilerM), (`Runtime.Shell, `Lean.Shell),
   (`Runtime.Library, `Lean.Compiler.InitAttr),
   (`Runtime.Uv.Loop, `Std.Internal.UV.Loop), (`Runtime.Uv.Timer, `Std.Internal.UV.Timer),
   (`Runtime.Uv.Net, `Std.Net.Addr), (`Runtime.Uv.Tcp, `Std.Internal.UV.TCP), (`Runtime.Uv.Udp, `Std.Internal.UV.UDP),
   (`Runtime.Uv.Dns, `Std.Internal.UV.DNS), (`Runtime.Uv.Interfaces, `Std.Net.Addr),
   (`Runtime.Uv.Signal, `Std.Internal.UV.Signal), (`Runtime.Uv.System, `Std.Internal.UV.System)]

/-- What an environment holds of built-in parsers, elaborators and attributes comes from all of Lean's modules, named or
not: Lean's own programs start them all (`lean_initialize`, lean/src/initialize/init.cpp). -/
def holdsBuiltins : Name := `Lean.Environment
def allBuiltins : Name := `Lean

def usage : String := "usage: backend <Module> <program.wasm> [<function>]"

def main (arguments : List String) : IO UInt32 := do
  let target :: output :: named := arguments | IO.eprintln usage; return 2
  let main ← match named with
    | [] => pure `main
    | [name] => pure name.toName
    | _ => IO.eprintln usage; return 2
  initSearchPath (← findSysroot)
  let load (modules : List Name) := importModules (modules.map ({ module := · })).toArray {}
  let asked := (← load [target.toName]).header.moduleNames
  let targets := target.toName :: if asked.contains holdsBuiltins then [allBuiltins] else []
  let imported := (← load targets).header.moduleNames
  let env ← load (targets ++ (runtimeParts.filter fun (_, provided) => imported.contains provided).map (·.1))
  let (module, missing) ← moduleOf env (.ofArray (imported.filter (· != target.toName))) main
  IO.FS.writeBinFile output module.bytes
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
