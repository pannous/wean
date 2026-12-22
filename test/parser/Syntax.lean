/-
Lean's own parser as the oracle of wean's (test/parser/oracle.sh): prints a file's syntax, one line a command, in the form
of notes/parser.md, after `parsed` or `error` nothing more; `no-oracle <reason>` where its imports are not to be had. Every
command is elaborated before the next is read, since it may change the grammar; what elaborating it says counts for nothing.
-/
import Lean
open Lean Parser Elab

/-- Nothing here changes how a file parses: proofs are left out, and each command is done before the next is read. -/
def options : Options := ({} : Options)
  |>.setBool `Elab.async false
  |>.setBool `linter.all false
  |>.setBool `debug.byAsSorry true
  |>.setBool `debug.proofAsSorry true

/-- The name `lean` gives a file of no known module; it stands in the kinds of local syntax: `_private._stdin.0.termFoo_`. -/
def mainModule := `_stdin

def quoted (text : String) : String := Id.run do
  let mut out := "\""
  for c in text.toList do
    out := match c with
      | '"' => out ++ "\\\""
      | '\\' => out ++ "\\\\"
      | '\n' => out ++ "\\n"
      | '\r' => out ++ "\\r"
      | '\t' => out ++ "\\t"
      | c => if c.val < 32 || c.val == 127 then out ++ "\\u00" ++ hex (c.toNat / 16) ++ hex (c.toNat % 16) else out.push c
  return out.push '"'
where hex (digit : Nat) : String := (Nat.digitChar digit).toString

partial def shown (out : String) : Syntax → String
  | .missing => out.push '-'
  | .atom _ text => out ++ quoted text
  | .ident _ raw .. => out.push '`' ++ raw.toString
  | .node _ kind children =>
    (children.foldl (fun out child => shown (out.push ' ') child) ((out.push '(') ++ toString kind)).push ')'

/-- Prints the file's syntax to `out`, up to the first error Lean's parser reports. -/
partial def printSyntax (file : String) (out : IO.FS.Handle) : IO Unit := do
  let input := mkInputContext (← IO.FS.readFile file) file
  let (header, start, messages) ← parseHeader input
  if ← sayError messages then return
  out.putStrLn (shown "" header)
  let (env, messages) ← processHeader ⟨header⟩ options {} input (mainModule := mainModule)
  if let some message := messages.toList.find? (·.severity == .error) then
    out.putStrLn s!"no-oracle {((← message.data.toString).splitOn "\n").head!}"
    return
  commands input start { Command.mkState env {} options with infoState.enabled := false } 0
where
  sayError (messages : MessageLog) : IO Bool := do
    let some first := messages.toList.find? (·.severity == .error) | return false
    out.putStrLn s!"error {first.pos.line}:{first.pos.column}: {" ".intercalate ((← first.data.toString).splitOn "\n")}"
    return true
  commands (input : InputContext) (at_ : ModuleParserState) (state : Command.State) (count : Nat) : IO Unit := do
    let scope := state.scopes.head!
    let context := { env := state.env, options := scope.opts, currNamespace := scope.currNamespace, openDecls := scope.openDecls }
    let (command, next, messages) := parseCommand input context at_ {}
    if ← sayError messages then return
    unless command.isOfKind ``Command.eoi do out.putStrLn (shown "" command)
    if isTerminalCommand command then
      out.putStrLn s!"parsed {if command.isOfKind ``Command.eoi then count else count + 1} commands"
      return
    let elaborate := Command.elabCommandTopLevel command
    let context := { fileName := input.fileName, fileMap := input.fileMap, cmdPos := at_.pos, snap? := none, cancelTk? := none }
    let after ← ((elaborate context).run state).toBaseIO
    commands input next (match after with | .ok (_, after) => after | .error _ => state) (count + 1)

unsafe def main : List String → IO UInt32
  | [file, out] => do
    enableInitializersExecution
    initSearchPath (← findSysroot)
    let handle ← IO.FS.Handle.mk out .write
    printSyntax file handle
    handle.flush
    return 0
  | _ => do
    IO.eprintln "Syntax <file.lean> <out>"
    return 2
