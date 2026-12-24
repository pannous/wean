import wean.Runtime.Signals
import wean.Runtime.Uv.Source

/-! Signals after lean/src/runtime/uv/signal.cpp. -/

namespace Runtime.Uv

/-- Who listens for one signal, all by the same file; each has a number of its own. -/
structure Listeners where
  signal : Wide
  file : Address
  watch : Watch
  takers : List (Nat × BaseIO Unit)

initialize listening : IO.Ref (List Listeners) ← IO.mkRef []
initialize takersMade : IO.Ref Nat ← IO.mkRef 0

/-- Tells all who listen when it comes, and goes on. -/
partial def hear (signal : Wide) (file : Address) : BaseIO Watch := watchFile file .reading do
  let came := (← (takeSignal file).toBaseIO).toOption.getD false
  let watch ← hear signal file
  let known ← listening.get
  listening.set <| known.map fun other => if other.signal == signal then { other with watch } else other
  if came then
    if let some listeners := known.find? (·.signal == signal) then
      for (_, take) in listeners.takers do take

def endTaking (signal : Wide) (taker : Nat) : BaseIO Unit := do
  let known ← listening.get
  let some listeners := known.find? (·.signal == signal) | return
  let others := known.filter (·.signal != signal)
  let takers := listeners.takers.filter (·.1 != taker)
  if takers.isEmpty then
    listening.set others
    listeners.watch.stop
    discard <| (unlisten signal listeners.file).toBaseIO
  else listening.set ({ listeners with takers } :: others)

/-- Begins to listen, and gives how to end it. -/
def takeEach (signal : Wide) (act : BaseIO Unit) : IO (BaseIO Unit) := do
  let taker ← takersMade.modifyGet fun count => (count, count + 1)
  let known ← listening.get
  match known.find? (·.signal == signal) with
  | some listeners =>
    let more := { listeners with takers := listeners.takers ++ [(taker, act)] }
    listening.set (more :: known.filter (·.signal != signal))
  | none =>
    let file ← listen signal
    listening.set ({ signal, file, watch := ← hear signal file, takers := [(taker, act)] } :: known)
  return endTaking signal taker

/-! ## Numbers -/

/-- Lean names the signals by their numbers on Linux; these are the ones it knows. -/
def knownSignals : List UInt32 := [1, 2, 3, 5, 6, 10, 12, 14, 15, 17, 18, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 31]
/-- Those with another number on the Mac. -/
def onMac : List (UInt32 × UInt32) := [(10, 30), (12, 31), (17, 20), (18, 19), (20, 18), (23, 16), (29, 23), (31, 12)]

def signalNumber (asked : UInt32) : BaseIO (Option UInt32) := do
  unless knownSignals.contains asked do return none
  return some <| match ← system with
    | .macArm => (onMac.lookup asked).getD asked
    | .linuxArm | .linuxX86 => asked

structure Signal where
  /-- None for one that Lean does not know, which nobody can listen for. -/
  number : Option UInt32
  source : Source Int
deriving Nonempty

namespace Signal

@[export lean_uv_signal_mk]
def new (number : Int32) (repeating : Bool) : IO Signal :=
  return { number := ← signalNumber number.toUInt32, source := ← Source.new repeating }

/-- The error of a number that no signal has (`EINVAL`). -/
def noSignal : UInt32 := 22

@[export lean_uv_signal_next]
def next (signal : Address) : IO (IO.Promise Int) := do
  let signal : Signal ← borrowed signal
  signal.source.next do
    let some number := signal.number | throw (← errorOf noSignal)
    let ending ← IO.mkRef (pure () : BaseIO Unit)
    let endOnce : BaseIO Unit := do (← ending.swap (pure ()))
    ending.set <| ← takeEach number.toUInt64 do
      unless signal.source.repeating do endOnce
      signal.source.come number.toNat
    return endOnce

@[export lean_uv_signal_stop] def stop (signal : Address) : IO Unit := do (← borrowed (α := Signal) signal).source.stop
@[export lean_uv_signal_cancel]
def cancel (signal : Address) : IO Unit := do (← borrowed (α := Signal) signal).source.cancel

end Signal
end Runtime.Uv
