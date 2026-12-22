import Backend.Emit

/-!
The compiler of Lean programs to WebAssembly: `backend <Module> <program.wasm>`. The module and the runtime are found
in LEAN_PATH, already elaborated.
-/

open Lean Backend

/-- The parts of the runtime, each with the module of Lean whose functions it provides. -/
def runtimeParts : List (Name × Name) :=
  [(`Runtime, `Init.Prelude), (`Runtime.Terms, `Lean.Expr), (`Runtime.Kernel, `Lean.Environment),
   (`Runtime.Interpreter, `Lean.Compiler.IR.CompilerM), (`Runtime.Shell, `Lean.Shell)]

def usage : String := "usage: backend <Module> <program.wasm>"

def main (arguments : List String) : IO UInt32 := do
  let [target, output] := arguments | IO.eprintln usage; return 2
  initSearchPath (← findSysroot)
  let load (modules : List Name) := importModules (modules.map ({ module := · })).toArray {}
  let imported := (← load [target.toName]).header.moduleNames
  let env ← load (target.toName :: (runtimeParts.filter fun (_, provided) => imported.contains provided).map (·.1))
  let (module, missing) ← moduleOf env (.ofArray (imported.filter (· != target.toName)))
  IO.FS.writeBinFile output module.bytes
  for name in missing do IO.eprintln s!"nobody provides {name}"
  return 0
