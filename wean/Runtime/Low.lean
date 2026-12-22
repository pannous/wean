import Runtime.Text

/-!
The calls of the host, by WASI, and the writing that needs no more than bytes: what the runtime itself has to say.
-/

namespace Runtime
open Backend.Layout

@[extern wasm "wasi_snapshot_preview1.fd_write"]
opaque hostWrite (file rows count written : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.fd_read"]
opaque hostRead (file rows count read : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.fd_seek"]
opaque hostSeek (file : Address) (offset : UInt64) (from_ to : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.proc_exit"]
opaque hostExit (code : Address) : BaseIO Unit
@[extern wasm "wasi_snapshot_preview1.args_sizes_get"]
opaque hostArgumentSizes (count bytes : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.args_get"]
opaque hostArguments (places bytes : Address) : BaseIO Address

/-! ## Values as places and back

The parts above the memory are ordinary Lean; here is the way between the two. -/

@[extern wasm inline "#1"] opaque addressOf {α : Type} (value : α) : Address
@[extern wasm inline "#1"] opaque valueAt {α : Type} [Nonempty α] (x : Address) : α
/-- The same as a step of its own, which happens once and is not moved to where the value is used: a function made there
would hold the address, and each call of it take the one owner. -/
@[extern wasm inline "#1"] opaque valueNow {α : Type} [Nonempty α] (x : Address) : BaseIO α

/-- Gives the place of a value to a function, for as long as that runs. -/
@[inline] def placed {α β : Type} (value : α) (use : Address → BaseIO β) : BaseIO β := do
  let x := addressOf value
  let result ← use x
  dropValue x
  return result

/-! ## Bytes -/

/-- A row of bytes for the host, how many it took, and what the other parts keep behind. -/
@[inline] def rowAt : Address := sharedAt.toUSize + 8
@[inline] def countAt' : Address := rowAt + 8
@[inline] def streamsAt : Address := countAt' + 4
@[inline] def runningAt : Address := streamsAt + word 3
@[inline] def folderNowAt : Address := runningAt + 4
@[inline] def panicEndsAt : Address := folderNowAt + 4
@[inline] def partsAt : Address := panicEndsAt + 4
@[inline] def framesAt : Address := partsAt + 4
@[inline] def framesEndAt : Address := framesAt + 4
@[inline] def queueAt : Address := framesEndAt + 4
@[inline] def tasksMadeAt : Address := queueAt + 4
@[inline] def currentAt : Address := tasksMadeAt + 4
/-- How many values were given. -/
@[inline] def givenAt : Address := currentAt + 4
@[inline] def stackAt : Address := givenAt + 4
@[inline] def stacksAt : Address := stackAt + 4

/-- Hands bytes to a call of the host; gives its error, zero for none. -/
@[inline] def withRow (call : Address → Address → Address → Address → BaseIO Address) (file bytes size : Address) :
    BaseIO Address := do
  store rowAt bytes
  store (rowAt + 4) size
  call file rowAt 1 countAt'

partial def writeAll (file bytes size : Address) : BaseIO Address := do
  if size == 0 then return 0
  let error ← withRow hostWrite file bytes size
  if error != 0 then return error
  let written ← load countAt'
  writeAll file (bytes + written) (size - written)

/-- Writes a line past any stream the program has set. -/
def complain (line : String) : BaseIO Unit := do
  placed (line ++ "\n") fun line => do discard <| writeAll 2 (textBytes line) (← textSize line)

/-- Ends the program for a fault that it cannot catch. -/
def stopWith (message : String) : BaseIO Unit := do
  complain message
  hostExit 1

end Runtime
