import wean.Runtime.Text
import wean.Runtime.System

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
@[inline] def rowAt : Address := sharedAt.toAddress + by_width 8 16
@[inline] def streamsAt : Address := rowAt + by_width 12 16
@[inline] def runningAt : Address := streamsAt + word 3
/-- What the stacks wait for that comes from outside. -/
@[inline] def eventsAt : Address := runningAt + word 1
@[inline] def panicEndsAt : Address := eventsAt + word 1
/-- Where the next object of the region that is made now goes. -/
@[inline] def regionEndAt : Address := panicEndsAt + word 1
@[inline] def framesAt : Address := regionEndAt + word 1
@[inline] def framesEndAt : Address := framesAt + word 1
@[inline] def queueAt : Address := framesEndAt + word 1
@[inline] def tasksMadeAt : Address := queueAt + word 1
@[inline] def currentAt : Address := tasksMadeAt + word 1
/-- How many values were given. -/
@[inline] def givenAt : Address := currentAt + word 1
@[inline] def stackAt : Address := givenAt + word 1
@[inline] def stacksAt : Address := stackAt + word 1
/-- Seconds and nanoseconds, 8 bytes each. -/
@[inline] def timeAt : Address := stacksAt + word 1
/-- Where the nanoseconds of what is measured now are added up; zero if nothing is. -/
@[inline] def measuredAt : Address := timeAt + 16
/-- Up to when they are. 8 bytes. -/
@[inline] def chargedAt : Address := measuredAt + word 1
/-- What the interpreted function that ended last gave. 8 bytes. -/
@[inline] def resultAt : Address := chargedAt + 8
/-- How many stacks run or hold up a task of those whose number is limited. -/
@[inline] def busyAt : Address := resultAt + 8
/-- How many may; zero before it is asked. -/
@[inline] def mostBusyAt : Address := busyAt + word 1
/-- Whether the stack that runs is one of them. -/
@[inline] def isBusyAt : Address := mostBusyAt + word 1

/-- Writes what the runtime has to say; an error of that is nobody's. -/
partial def writeAll (file : Wide) (bytes size : Address) : BaseIO Unit := do
  if size == 0 then return
  let written ← C.write file bytes size.toUInt64
  if failedWide written then return
  writeAll file (bytes + written.toAddress) (size - written.toAddress)

/-- Writes a line past any stream the program has set. -/
def complain (line : String) : BaseIO Unit := do
  placed (line ++ "\n") fun line => do writeAll 2 (textBytes line) (← textSize line)

/-- Reports to the stream that the program has set for errors, so that it can be caught like all that is written there. -/
def report (line : String) : BaseIO Unit := do discard (IO.eprintln line).toBaseIO

/-- Ends the program for a fault that it cannot catch. -/
def stopWith (message : String) : BaseIO Unit := do
  complain message
  C.exit 1

/-- Lean's own words. They take no memory: a text of the program lies there from its start. -/
@[export wean_out_of_memory]
def saysOutOfMemory : BaseIO Address := do
  placed "INTERNAL PANIC: out of memory\n" fun line => do writeAll 2 (textBytes line) (← textSize line)
  C.exit 1
  trap

/-- What a program does that must not be: it goes on, unless it is asked to end then. -/
def panicked (message : String) : BaseIO Unit := do
  if (← load panicEndsAt) != 0 then stopWith message else report message

/-! ## Texts of C, and the time -/

/-- A text of C's memory as one of ours. -/
def textOfC (place : Wide) : BaseIO Address := do
  let size := (← C.strlen place).toAddress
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

/-- A number of units of `10 ^ -point`, with three digits, as `std::setprecision(3)` writes them. -/
def threeDigits (value point : Nat) : String :=
  let unit := 10 ^ ((toString value).length - 3)
  let value := (value + unit / 2) / unit * unit
  let one := 10 ^ point
  let rest := ((toString (one + value % one)).drop 1).dropEndWhile '0' |>.toString
  if rest.isEmpty then toString (value / one) else s!"{value / one}.{rest}"

def timeText (nanoseconds : Nat) : String :=
  if nanoseconds < nanosecondsOfSecond.toNat then threeDigits nanoseconds 6 ++ "ms" else threeDigits nanoseconds 9 ++ "s"

/-! ## Measures

One runs at a time, so all time is that of one measure: when another begins or goes on, the time since the last change
is added to the one that ran. -/

def chargeMeasure : BaseIO Unit := do
  let measured ← load measuredAt
  if measured != 0 then store64 measured ((← load64 measured) + ((← nanoseconds .steady) - (← load64 chargedAt)))

def goOnMeasuring : BaseIO Unit := do
  if (← load measuredAt) != 0 then store64 chargedAt (← nanoseconds .steady)

/-- What is measured from now on, or zero. -/
def measure (place : Address) : BaseIO Unit := do
  chargeMeasure
  store measuredAt place
  goOnMeasuring

end Runtime
