import Backend.Emit

/-!
The compiler of Lean programs to WebAssembly: `backend <Module> <program.wasm>`. The module and the runtime are found
in LEAN_PATH, already elaborated.
-/

open Lean Backend

def runtimeModule : Name := `Runtime

def usage : String := "usage: backend <Module> <program.wasm>"

def main (arguments : List String) : IO UInt32 := do
  let [target, output] := arguments | IO.eprintln usage; return 2
  initSearchPath (← findSysroot)
  let env ← importModules #[{ module := target.toName }, { module := runtimeModule }] {}
  let (module, missing) ← moduleOf env
  IO.FS.writeBinFile output module.bytes
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
