import Runtime.Text
import Runtime.System

/-!
The words the parts of the runtime share, and the writing that needs no more than bytes: what the runtime itself has to
say.
-/

namespace Runtime
open Backend.Layout

/-! ## Values as places and back

The parts above the memory are ordinary Lean; here is the way between the two. -/

/-- The value is given away: who only looks at it takes `placed`. -/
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

/-- A value that stays the caller's. -/
@[inline] def borrowed {α : Type} [Nonempty α] (x : Address) : BaseIO α := do
  keepValue x
  return valueAt x

private unsafe def runNow {α : Type} [Nonempty α] (act : BaseIO α) : α := unsafeBaseIO act
/-- The answer of an action that only reads values and makes new ones. -/
@[implemented_by runNow] def answerOf {α : Type} [Nonempty α] (_ : BaseIO α) : α := Classical.ofNonempty

/-! ## Bytes -/

/-- Room for what a function of C gives beside its result, and what the other parts keep behind. -/
@[inline] def rowAt : Address := sharedAt.toUSize + 8
@[inline] def streamsAt : Address := rowAt + 12
@[inline] def runningAt : Address := streamsAt + word 3
/-- What the stacks wait for that comes from outside. -/
@[inline] def eventsAt : Address := runningAt + 4
@[inline] def panicEndsAt : Address := eventsAt + 4
/-- Where the next object of the region that is made now goes. -/
@[inline] def regionEndAt : Address := panicEndsAt + 4
@[inline] def framesAt : Address := regionEndAt + 4
@[inline] def framesEndAt : Address := framesAt + 4
@[inline] def queueAt : Address := framesEndAt + 4
@[inline] def tasksMadeAt : Address := queueAt + 4
@[inline] def currentAt : Address := tasksMadeAt + 4
/-- How many values were given. -/
@[inline] def givenAt : Address := currentAt + 4
@[inline] def stackAt : Address := givenAt + 4
@[inline] def stacksAt : Address := stackAt + 4
/-- Seconds and nanoseconds, 8 bytes each. -/
@[inline] def timeAt : Address := stacksAt + 4

/-- Writes what the runtime has to say; an error of that is nobody's. -/
partial def writeAll (file : Wide) (bytes size : Address) : BaseIO Unit := do
  if size == 0 then return
  let written ← C.write file bytes size.toUInt64
  if failedWide written then return
  writeAll file (bytes + written.toUSize) (size - written.toUSize)

/-- Writes a line past any stream the program has set. -/
def complain (line : String) : BaseIO Unit := do
  placed (line ++ "\n") fun line => do writeAll 2 (textBytes line) (← textSize line)

/-- Reports to the stream that the program has set for errors, so that it can be caught like all that is written there. -/
def report (line : String) : BaseIO Unit := do discard (IO.eprintln line).toBaseIO

/-- Ends the program for a fault that it cannot catch. -/
def stopWith (message : String) : BaseIO Unit := do
  complain message
  C.exit 1

/-- What a program does that must not be: it goes on, unless it is asked to end then. -/
def panicked (message : String) : BaseIO Unit := do
  if (← load panicEndsAt) != 0 then stopWith message else report message

/-! ## Texts of C, and the time -/

/-- A text of C's memory as one of ours. -/
def textOfC (place : Wide) : BaseIO Address := do
  let size := (← C.strlen place).toUSize
  let x ← newText size 0 size
  discard <| C.memcpy (textBytes x) place size.toUInt64
  store (x.past textLengthAt) (← countChars (textBytes x) (textBytes x + size) 0)
  return x

inductive Clock where
  | real | steady

def nanosecondsOfSecond : UInt64 := 1000000000

def nanoseconds (clock : Clock) : BaseIO UInt64 := do
  let code ← match clock with
    | .real => pure 0
    | .steady => do pure (← numbers).steadyClock
  discard <| C.clockGettime code timeAt
  return (← load64 timeAt) * nanosecondsOfSecond + (← load64 (timeAt + 8))

end Runtime
