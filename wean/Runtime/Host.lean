import Runtime.Array
import Runtime.Low

/-!
What a program does with the host: streams, results of actions, start and end.
-/

namespace Runtime
open Backend.Layout

/-! ## Streams -/

/-- What went wrong, by the host's number. -/
def hostError (code : Address) : IO.Error := .otherError code.toUInt32 s!"the host's error {code}"

/-- A handle is a boxed number of a file. -/
def fileOf (handle : Address) : BaseIO Address := unboxWord handle
unsafe def handleOf (file : Address) : BaseIO IO.FS.Handle := return @valueAt _ ⟨unsafeCast ()⟩ (← boxWord file)

def finished (error : Address) : IO Unit := if error == 0 then pure () else throw (hostError error)

@[export lean_io_prim_handle_put_str]
def putText (handle text : Address) : IO Unit := do
  finished (← writeAll (← fileOf handle) (textBytes text) (← textSize text))

@[export lean_io_prim_handle_flush]
def flush (_ : Address) : IO Unit := pure ()

/-- One line with its end, read byte by byte: no byte after it is taken from the host. -/
partial def lineFrom (file text : Address) : IO Address := do
  let text ← textWithRoom text 1
  let size ← textSize text
  let place := textBytes text + size
  let error ← withRow hostRead file place 1
  if error != 0 then
    drop text
    throw (hostError error)
  if (← load countAt') == 0 then
    store8 place 0
    return text
  store (text.past textSizeAt) (size + 2)
  store8 (place + 1) 0
  if (← load8 place) == 10 then return text
  lineFrom file text

@[export lean_io_prim_handle_get_line]
def getLine (handle : Address) : IO String := do
  let text ← lineFrom (← fileOf handle) (← emptyText)
  store (text.past textLengthAt) (← countChars (textBytes text) (textBytes text + (← textSize text)) 0)
  return valueAt text

/-- The stream a program has set for one of the three standard files, else the file's own. -/
unsafe def streamOf (file : Address) : BaseIO IO.FS.Stream := do
  let known ← load (streamsAt + word file)
  if known != 0 then
    keep known
    return valueAt known
  return IO.FS.Stream.ofHandle (← handleOf file)

unsafe def setStream (file : Address) (stream : IO.FS.Stream) : BaseIO IO.FS.Stream := do
  let before ← streamOf file
  let known ← load (streamsAt + word file)
  if known != 0 then drop known
  store (streamsAt + word file) (addressOf stream)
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
    if code != 0 then hostExit (code &&& 0xff)
  else
    complain s!"uncaught exception: {(valueAt (← fieldOf result 0) : IO.Error)}"
    hostExit 1
  return nothing

@[export wean_missing]
def missing (name : String) : BaseIO Address := do
  complain s!"nobody provides {name}"
  hostExit 1
  return nothing

@[export lean_io_exit]
def exit (code : UInt8) : BaseIO Address := do
  hostExit code.toUSize
  return nothing

@[export lean_panic_fn_borrowed]
def panic (default : Address) (message : String) : BaseIO Address := do
  complain message
  keepValue default
  return default

partial def textAt (place stop : Address) : BaseIO Address := do
  if (← load8 stop) == 0 then textOf place (stop - place) else textAt place (stop + 1)

/-- The list of the first `count` texts whose places lie at `places`, before a list. -/
partial def textsFrom (places count list : Address) : BaseIO Address := do
  if count == 0 then return list
  let place ← load (places + word (count - 1))
  textsFrom places (count - 1) (← newPair 1 (← textAt place place) list)

/-- What the program was called with, without its own name. -/
@[export wean_arguments]
def arguments : BaseIO Address := do
  discard <| hostArgumentSizes rowAt (rowAt + 4)
  let count ← load rowAt
  let room ← allocate (fieldsAt.toUSize + word count + (← load (rowAt + 4))) 0 0
  let places := room.past fieldsAt
  discard <| hostArguments places (places + word count)
  let list ← if count == 0 then pure nothing else textsFrom (places + 4) (count - 1) nothing
  release room
  return list

end Runtime
