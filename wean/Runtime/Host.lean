import wean.Runtime.Task

/-!
What a program does with the system: streams, results of actions, start and end.
-/

namespace Runtime
open Backend.Layout

/-! ## Streams -/

/-- A handle holds the system's number of a file, which is closed with the last owner of the handle. -/
def fileOf (handle : Address) : BaseIO UInt32 := load32 (handle.past fieldsAt)
def newHandle (file : UInt32) : BaseIO Address := do
  let x ← allocate (fieldsAt.toAddress + word 1) 0 Tag.handle.code.toAddress
  store (x.past fieldsAt) file.toAddress
  return x
unsafe def handleOf (file : UInt32) : BaseIO IO.FS.Handle := return @valueAt _ ⟨unsafeCast ()⟩ (← newHandle file)

/-- Reads what there is, up to `size` bytes; none are at the end. -/
partial def readSome (file : UInt32) (place size : Address) : IO Address := do
  waitUntilReady file .reading
  let count ← C.read file.toUInt64 place (min size mostAtOnce).toUInt64
  if failedWide count && (← wouldWait) then readSome file place size else return (← given count).toAddress

partial def writeWhole (file : UInt32) (bytes size : Address) : IO Unit := do
  if size == 0 then return
  waitUntilReady file .writing
  let count ← C.write file.toUInt64 bytes (min size mostAtOnce).toUInt64
  let written ← if failedWide count && (← wouldWait) then pure 0 else do pure (← given count).toAddress
  writeWhole file (bytes + written) (size - written)

/-- Goes to a place of a file and gives where that is. -/
def seek (file : UInt32) (offset : Wide) (origin : Origin) : IO Wide := do
  given (← C.lseek file.toUInt64 offset origin.code)

@[export lean_io_prim_handle_put_str]
def putText (handle text : Address) : IO Unit := do writeWhole (← fileOf handle) (textBytes text) (← textSize text)

@[export lean_io_prim_handle_flush]
def flush (_ : Address) : IO Unit := pure ()

def lineEnd : Address := 10
/-- What is read at once of a file in which one can step back. -/
def lineBlock : Address := 256

/-- How many bytes of `count` belong to the line, its end with them. -/
partial def bytesOfLine (place count taken : Address) : BaseIO Address := do
  if taken == count then return count
  if (← load8 (place + taken)) == lineEnd then return taken + 1
  bytesOfLine place count (taken + 1)

/-- One line with its end. No byte after it is taken from the system: where one cannot step back, as in a pipe, the line is
read byte by byte. -/
partial def lineFrom (file : UInt32) (text block : Address) : IO Address := do
  let text ← textWithRoom text block
  let size ← textSize text
  let place := textBytes text + size
  let count ← try readSome file place block
    catch error =>
      drop text
      throw error
  let taken ← bytesOfLine place count 0
  if taken != count then
    discard <| seek file (taken.toUInt64 - count.toUInt64) .here
  store (text.past textSizeAt) (size + taken + 1)
  store8 (place + taken) 0
  if count == 0 then return text
  if (← load8 (place + taken - 1)) == lineEnd then return text
  lineFrom file text (if block == 1 then 1 else size + taken + block)

@[export lean_io_prim_handle_get_line]
def getLine (handle : Address) : IO String := do
  let file ← fileOf handle
  let canStepBack := !failedWide (← C.lseek file.toUInt64 0 Origin.here.code)
  let text ← lineFrom file (← emptyText) (if canStepBack then lineBlock else 1)
  store (text.past textLengthAt) (← countChars (textBytes text) (textBytes text + (← textSize text)) 0)
  return valueAt text

/-- The stream a program has set for one of the three standard files, else the file's own. -/
unsafe def streamOf (file : UInt32) : BaseIO IO.FS.Stream := do
  let known ← load (streamsAt + word file.toAddress)
  if known != 0 then
    keep known
    return valueAt known
  return IO.FS.Stream.ofHandle (← handleOf file)

unsafe def setStream (file : UInt32) (stream : IO.FS.Stream) : BaseIO IO.FS.Stream := do
  let before ← streamOf file
  let known ← load (streamsAt + word file.toAddress)
  if known != 0 then drop known
  store (streamsAt + word file.toAddress) (addressOf stream)
  return before

@[export lean_get_stdin] unsafe def getStdin : BaseIO IO.FS.Stream := streamOf 0
@[export lean_get_stdout] unsafe def getStdout : BaseIO IO.FS.Stream := streamOf 1
@[export lean_get_stderr] unsafe def getStderr : BaseIO IO.FS.Stream := streamOf 2
@[export lean_get_set_stdin] unsafe def setStdin (stream : IO.FS.Stream) : BaseIO IO.FS.Stream := setStream 0 stream
@[export lean_get_set_stdout] unsafe def setStdout (stream : IO.FS.Stream) : BaseIO IO.FS.Stream := setStream 1 stream
@[export lean_get_set_stderr] unsafe def setStderr (stream : IO.FS.Stream) : BaseIO IO.FS.Stream := setStream 2 stream

/-! ## Start and end -/

/-- Ends the program with what its last action gave: the error, or the code of a program that gives one. -/
@[export wean_finish]
def finish (result givesCode : Address) : BaseIO Address := do
  if (← tagOf result) == 0 then
    let code ← if givesCode == 0 then pure 0 else unboxWord (← fieldOf result 0)
    if code != 0 then C.exit (code &&& 0xff).toUInt64
  else
    complain s!"uncaught exception: {(valueAt (← fieldOf result 0) : IO.Error)}"
    C.exit 1
  return nothing

@[export wean_missing]
def missing (name : String) : BaseIO Address := do
  complain s!"nobody provides {name}"
  C.exit 1
  return nothing

@[export lean_io_exit]
def exit (code : UInt8) : BaseIO Address := do
  C.exit code.toUInt64
  return nothing

@[export lean_panic_fn_borrowed]
def panic (default : Address) (message : String) : BaseIO Address := do
  panicked message
  keepValue default
  return default

@[export lean_internal_set_exit_on_panic]
def setPanicEnds (ends : Bool) : BaseIO Unit := store panicEndsAt (if ends then 1 else 0)

@[export lean_string_utf8_get_bang]
def textGetOrPanic (x position : Address) : BaseIO UInt32 := do
  let char ← charAt x position
  if char != noChar then return char.toUInt32
  discard <| panic nothing "Error: invalid `String.Pos` at `String.get!`"
  return defaultChar

/-- A number of C's memory that has so many bytes, at most 8. -/
def numberAt (place size : Wide) : BaseIO Wide := do
  store64 rowAt 0
  discard <| C.memcpy rowAt place size
  load64 rowAt

def pointerBytes : Wide := 8
/-- A pointer of C's memory. -/
def pointerAt (place : Wide) : BaseIO Wide := numberAt place pointerBytes

/-- The list of the texts whose places stand from `place` on, up to a null pointer. -/
partial def textsFrom (place : Wide) : BaseIO (List String) := do
  let text ← pointerAt place
  if text == 0 then return [] else
  let first : String := valueAt (← textOfC text)
  return first :: (← textsFrom (place + pointerBytes))

/-- What the program was called with, without its own name. -/
@[export wean_arguments]
def arguments : BaseIO (List String) := return (← textsFrom (← argumentsPlace)).tail

end Runtime
