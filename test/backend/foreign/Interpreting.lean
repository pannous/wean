import Extending
open Lean Elab
def timed (count : Nat → Nat) : IO (Nat × Nat) := do
  let start ← IO.monoMsNow
  let counted := count 3000000
  IO.println s!"{counted}"
  return (counted, (← IO.monoMsNow) - start)

/-- What a module of the program's package adds to Lean is there, and its functions run compiled. -/
unsafe def main (arguments : List String) : IO UInt32 := do
  initSearchPath (← findSysroot) (arguments.map System.FilePath.mk)
  enableInitializersExecution
  let env ← importModules #[{ module := `Extending }] {} (loadExts := true)
  let count ← IO.ofExcept (env.evalConst (Nat → Nat) {} ``Extending.count)
  let (wanted, own) ← timed Extending.count
  let (given, taken) ← timed count
  IO.println s!"{wanted == given}"
  IO.println (if taken < 5 * own + 100 then "compiled" else s!"interpreted: {taken} ms in the place of {own}")
  let source := "@[mine] def a := 1\n#mine x\nset_option mine.size 5 in\n#mine y\n#eval Extending.count 10\nrun_meta Lean.logInfo m!\"{← Lean.Meta.whnf (Lean.mkConst ``a)}\""
  let input := Parser.mkInputContext source "<input>"
  let (header, state, messages) ← Parser.parseHeader input
  let state ← IO.processCommands input state (Command.mkState env messages {})
  for message in state.commandState.messages.toList do IO.print (← message.toString)
  return 0
