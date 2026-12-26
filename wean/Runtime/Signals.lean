import wean.Runtime.World

/-!
Signals that the program listens for. No function of ours could be called when one comes, so the system keeps them in a
file that becomes ready to read: a kernel queue on the Mac, a `signalfd` on Linux.
-/

namespace Runtime
open Backend.Layout

namespace C
@[extern wasm "c.kqueue"] opaque kqueue : BaseIO UInt32
/-- Enters what is to be watched, and takes what has come. -/
@[extern wasm "c.kevent"]
opaque kevent (queue : Wide) (changes : Address) (count : Wide) (events : Address) (room : Wide) (patience : Address) :
  BaseIO UInt32
@[extern wasm "c.signalfd"] opaque signalfd (file : Wide) (signals : Address) (how : Wide) : BaseIO UInt32
@[extern wasm "c.sigprocmask"] opaque sigprocmask (how : Wide) (signals : Address) (before : Wide) : BaseIO UInt32
end C

/-- The signals that have such a file. -/
initialize listenedFor : IO.Ref (List Wide) ← IO.mkRef []

@[inline] def nullPointer : Wide := 0
@[inline] def defaultAction : Wide := 0

/-! ## The Mac's queue -/

@[inline] def signalFilter : UInt64 := 0xfffa
/-- Adds what is asked for, and forgets what was taken (`EV_ADD`, `EV_CLEAR`). -/
@[inline] def addsAndClears : UInt64 := 0x21
def queueEventBytes : Nat := 32

/-- C's `kevent`: what is watched, how, and four words that a signal does not need. -/
def signalEvent (number : Wide) : ByteArray :=
  bytesOfNumber number 8 ++ bytesOfNumber signalFilter 2 ++ bytesOfNumber addsAndClears 2 ++
    ⟨.replicate (queueEventBytes - 12) 0⟩

/-- Signals that do nothing by themselves on the Mac: urgent data, going on, a child's end, input, the window's size, a
question for the state. To ignore the end of a child would take its result away. -/
def harmlessOnMac : List Wide := [16, 19, 20, 23, 28, 29]

/-! ## Linux's file -/

inductive MaskChange where
  | block | unblock
def MaskChange.code (change : MaskChange) : Wide := change.ctorIdx.toUInt64

@[inline] def noFileYet : Wide := 0xffffffffffffffff
/-- C's `sigset_t` and `signalfd_siginfo` have the same size. -/
def signalSetBytes : Nat := 128

def onSignalSet (number : Wide) (call : Address → BaseIO UInt32) : BaseIO UInt32 :=
  onBytes (bytesOfNumber (1 <<< (number - 1)) signalSetBytes) fun signals _ => call signals

def changeMask (change : MaskChange) (number : Wide) : BaseIO Unit := do
  discard <| onSignalSet number (C.sigprocmask change.code · nullPointer)

/-! ## Both -/

/-- Gives the file that is ready once the signal has come, which then does nothing else. -/
def listen (number : Wide) : IO UInt32 := do
  let file ← match ← system with
    | .macArm => do
      let queue ← C.kqueue
      finished queue
      let entered ← onBytes (signalEvent number) fun event _ =>
        C.kevent queue.toUInt64 event 1 0 0 0
      finished entered
      unless harmlessOnMac.contains number do discard <| C.signal number ignoreSignal
      pure queue
    | .linuxArm | .linuxX86 => do
      changeMask .block number
      let file ← onSignalSet number (C.signalfd noFileYet · ((← numbers).closesOnExec ||| (← numbers).neverWaits))
      finished file
      pure file
  listenedFor.modify (number :: ·)
  return file

/-- Takes the signal out of its file; false if none was there. -/
def takeSignal (file : UInt32) : IO Bool := do
  let taken ← filled signalSetBytes.toAddress fun to => do
    match ← system with
    | .macArm =>
      let count ← onBytes ⟨.replicate 16 0⟩ fun atOnce _ => C.kevent file.toUInt64 0 0 to 1 atOnce
      finished count
      return count.toAddress
    | .linuxArm | .linuxX86 =>
      let count ← C.read file.toUInt64 to signalSetBytes.toUInt64
      if failedWide count && (← wouldWait) then return 0 else return (← given count).toAddress
  return taken.size != 0

/-- Lets the signal do what it does by itself. -/
def restoreSignal (number : Wide) : BaseIO Unit := do
  match ← system with
  | .macArm => discard <| C.signal number defaultAction
  | .linuxArm | .linuxX86 => changeMask .unblock number

def unlisten (number : Wide) (file : UInt32) : IO Unit := do
  while ← takeSignal file do pure ()
  discard <| C.close file.toUInt64
  restoreSignal number
  listenedFor.modify (·.erase number)

/-- What a new process does before it becomes another program. -/
def unlistenAll : BaseIO Unit := do for number in ← listenedFor.get do restoreSignal number

end Runtime
