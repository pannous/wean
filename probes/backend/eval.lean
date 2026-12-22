import Lean
/-! `eval <file.lean>`: a file with imports is elaborated by Lean's own frontend; its macros, attributes and commands run
in the interpreter. -/
open Lean

unsafe def main (names : List String) : IO UInt32 := do
  initSearchPath (← findSysroot)
  enableInitializersExecution
  let [path] := names | throw <| .userError "usage: eval <file.lean>"
  let text ← IO.FS.readFile path
  let env? ← Elab.runFrontend text {} path `Probe
  return if env?.isSome then 0 else 1
