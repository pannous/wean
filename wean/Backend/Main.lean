import Backend.Emit

/-!
The compiler of Lean programs to WebAssembly: `backend <Module> <program.wasm>`. The module and the runtime are found
in LEAN_PATH, already elaborated.
-/

open Lean Backend

def runtimeModule : Name := `Runtime
/-- The part of the runtime for programs that work with Lean's terms, and the module such a program imports. -/
def termsModule : Name := `Runtime.Terms
def termsNeededBy : Name := `Lean.Expr

def usage : String := "usage: backend <Module> <program.wasm>"

def main (arguments : List String) : IO UInt32 := do
  let [target, output] := arguments | IO.eprintln usage; return 2
  initSearchPath (← findSysroot)
  let load (runtime : Array Name) := importModules (#[target.toName] ++ runtime |>.map ({ module := · })) {}
  let env ← load #[runtimeModule]
  let env ← if env.header.moduleNames.contains termsNeededBy then load #[runtimeModule, termsModule] else pure env
  let (module, missing) ← moduleOf env
  IO.FS.writeBinFile output module.bytes
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
