import Lean
open Lean

/-! A Lean file without imports read, elaborated and checked: `front <file.lean>`. -/

def main (arguments : List String) : IO UInt32 := do
  let [file] := arguments | IO.eprintln "front <file.lean>"; return 2
  let source ← IO.FS.readFile file
  let context := Parser.mkInputContext source file
  let (header, parserState, messages) ← Parser.parseHeader context
  let (env, messages) ← Elab.processHeader header {} messages context
  let state ← Elab.IO.processCommands context parserState (Elab.Command.mkState env messages {})
  for message in state.commandState.messages.toList do IO.print (← message.toString)
  return if state.commandState.messages.hasErrors then 1 else 0
