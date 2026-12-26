import wean.Runtime.File
import wean.Runtime.Signals

/-!
Other programs that this one starts (lean/src/runtime/process.cpp).
-/

namespace Runtime
open Backend.Layout IO.Process

/-! ## A child: the three handles, or nothing, then its number and whether it leads a session of its own -/

@[inline] def processPlace (child : Address) : Address := fieldPlace child 3
@[inline] def leadsPlace (child : Address) : Address := processPlace child + 4
def scalarBytesOfChild : Address := 8

def newChild (input output errors : Address) (process : UInt32) (leads : Address) : BaseIO Address := do
  let child ← newConstructor 0 3 scalarBytesOfChild
  store (fieldPlace child 0) input
  store (fieldPlace child 1) output
  store (fieldPlace child 2) errors
  store32 (processPlace child) process
  store8 (leadsPlace child) leads
  return child

/-! ## Starting -/

/-- One of the three standard files of a child: its number there, what the child takes for it, and what the parent keeps
of a pipe. -/
structure Side where
  number : UInt32
  direction : Direction
  mode : Stdio
  theirs : UInt32 := noFile
  ours : UInt32 := noFile

def closeSide (file : UInt32) : BaseIO Unit := do unless file == noFile do discard <| C.close file.toUInt64

/-- Our end of a pipe never waits, so that other tasks go on; no other program has it. -/
def Side.opened (side : Side) : IO Side := do
  if side.mode matches .inherit then return side
  if side.mode matches .null then
    return { side with theirs := ← openFile "/dev/null" (if side.direction matches .reading then .read else .write) }
  finished (← C.pipe rowAt)
  let (readEnd, writeEnd) := (← load32 rowAt, ← load32 (rowAt + 4))
  let side := match side.direction with
    | .reading => { side with theirs := readEnd, ours := writeEnd }
    | .writing => { side with theirs := writeEnd, ours := readEnd }
  for file in [readEnd, writeEnd] do discard <| C.fcntl file.toUInt64 setFileFlags closesOnExec
  discard <| C.fcntl side.ours.toUInt64 setStateFlags (← numbers).neverWaits
  return side

/-- The names of all variables, from the place of the first one on. -/
def variableNames : BaseIO (List String) := do
  let first ← pointerAt (← environmentPlace)
  if first == 0 then return []
  return (← textsFrom first).map fun entry => ((entry.splitOn "=").head?).getD ""

def exitAsLost : Wide := 255

/-- What the child does until the other program takes its place; only what fails lets it end here. -/
def becomeProgram (args : SpawnArgs) (words : Address) (sides : List Side) : BaseIO Unit := do
  unlistenAll
  unless args.inheritEnv do
    for name in ← variableNames do discard <| placed name fun name => C.unsetenv (textBytes name)
  for (name, value) in args.env do
    discard <| placed name fun name => match value with
      | some value => placed value fun value => C.setenv (textBytes name) (textBytes value) 1
      | none => C.unsetenv (textBytes name)
  for side in sides do
    unless side.theirs == noFile do discard <| C.dup2 side.theirs.toUInt64 side.number.toUInt64
  if let some folder := args.cwd then
    if failed (← placed folder.toString fun folder => C.chdir (textBytes folder)) then
      complain s!"could not change directory to {folder}"
      C.exit exitAsLost
  if args.setsid then discard <| C.setsid
  discard <| placed args.cmd fun program => C.execvp (textBytes program) words
  complain s!"could not execute external process '{args.cmd}'"
  C.exit exitAsLost

/-- Copies of the texts in C's memory, their places in a row that ends with a null pointer. -/
def rowOfTexts (texts : List String) : BaseIO Address := do
  let row := (← allocate (fieldsAt.toAddress + 8 * (texts.length + 1).toAddress) 0 0).past fieldsAt
  fillRow row texts
  return row
where
  fillRow (place : Address) : List String → BaseIO Unit
    | [] => store64 place 0
    | text :: rest => do
      store64 place (← placed text fun text => C.strdup (textBytes text))
      fillRow (place + 8) rest

partial def freeTexts (place : Address) : BaseIO Unit := do
  let text ← load64 place
  if text == 0 then return
  C.free text
  freeTexts (place + 8)

unsafe def handleOrNothing (side : Side) : BaseIO Address := do
  if side.ours == noFile then return nothing else return addressOf (← handleOf side.ours)

@[export lean_io_process_spawn]
unsafe def spawnProgram (args : SpawnArgs) : IO NonScalar := do
  let input ← Side.opened { number := 0, direction := .reading, mode := args.stdin }
  let output ← Side.opened { number := 1, direction := .writing, mode := args.stdout }
  let errors ← Side.opened { number := 2, direction := .writing, mode := args.stderr }
  let sides := [input, output, errors]
  let words ← rowOfTexts (args.cmd :: args.args.toList)
  let process ← C.fork
  if process == 0 then becomeProgram args words sides
  let error ← lastError
  freeTexts words
  release (words - fieldsAt.toAddress)
  for side in sides do closeSide side.theirs
  if failed process then
    for side in sides do closeSide side.ours
    throw (← errorOf error)
  return valueAt (← newChild (← handleOrNothing input) (← handleOrNothing output) (← handleOrNothing errors) process
    (if args.setsid then 1 else 0))

/-! ## What becomes of it -/

/-- A program that a signal ended gives 128 and the signal's number, as in a shell. -/
def exitCode (status : UInt32) : UInt32 :=
  let signal := status &&& 0x7f
  if signal == 0 then ((status >>> 8) &&& 0xff) else 128 + signal

def endOf (child : Address) : IO (Option UInt32) := do
  let process ← C.waitpid (← load32 (processPlace child)).toUInt64 rowAt waitAtOnce
  finished process
  if process == 0 then return none else return some (exitCode (← load32 rowAt))

@[export lean_io_process_child_try_wait]
def tryWait (_config child : Address) : IO (Option UInt32) := endOf child
@[export lean_io_process_child_wait]
def waitForEnd (_config child : Address) : IO UInt32 := askUntil (endOf child)

@[export lean_io_process_child_kill]
def killChild (_config child : Address) : IO Unit := do
  let process := (← load32 (processPlace child)).toUInt64
  finished (← if (← load8 (leadsPlace child)) != 0 then C.killpg process killSignal else C.kill process killSignal)

@[export lean_io_process_child_pid]
def childNumber (_config child : Address) : BaseIO UInt32 := do
  let process ← load32 (processPlace child)
  drop child
  return process

/-- The child without its input, which ends once nobody has it. -/
@[export lean_io_process_child_take_stdin]
def takeInput (_config child : Address) : IO NonScalar := do
  let keptField (index : Address) : BaseIO Address := loadKept (fieldPlace child index)
  let (input, output, errors) := (← keptField 0, ← keptField 1, ← keptField 2)
  let rest ← newChild nothing output errors (← load32 (processPlace child)) (← load8 (leadsPlace child))
  drop child
  return valueAt (← newPair 0 input rest)

end Runtime
