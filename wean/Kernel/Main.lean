import wean.Kernel.Export

/-!
wean's kernel as a checker of export files: kernel <file.ndjson>…
A line for each declaration: accepted, refused (with the reason), differs (accepted, but the file states something else
beside it), or gave up (no verdict: a limit, or a form the kernel doesn't know).
-/

namespace Kernel

/-- A line that cannot be read ends the file, as nothing after it is sure. -/
partial def judgeLines (input : IO.FS.Handle) (file : ExportFile) (state : State) : IO State := do
  let line ← input.getLine
  if line.isEmpty then
    unless file.described do IO.println "unreadable: no line describes the file"
    return state
  let text := line.trimAsciiEnd.toString
  if text.isEmpty && file.described then return ← judgeLines input file state
  match (readLine text).run file |>.run {} |>.run state with
  | .ok (verdicts, file) state =>
    verdicts.forM fun verdict => IO.println ((verdict.splitOn "\n").headD "")
    judgeLines input file state
  | .error stop state =>
    IO.println s!"unreadable: {match stop with | .refused why => toString why | .gaveUp why => toString why}"
    return state

end Kernel

/-- What is declared in one file stands in the next. -/
def main (paths : List String) : IO Unit :=
  discard <| paths.foldlM (init := {}) fun state path =>
    IO.FS.withFile ⟨path⟩ .read fun input => Kernel.judgeLines input {} state
