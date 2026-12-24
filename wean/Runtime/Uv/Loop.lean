import wean.Runtime.Task

/-!
What libuv's event loop is for Lean (lean/src/runtime/uv/event_loop.cpp): actions that begin when something comes from
outside. Here they are tasks like all others, so nothing is locked, and there is no thread of a loop.
-/

namespace Runtime.Uv
open Backend.Layout

/-- An action that waits for its event. -/
structure Watch where
  event : Address
  isWaiting : IO.Ref Bool
deriving Nonempty

/-- Gives up what is watched for, also if it has come and the action has not begun. -/
def Watch.stop (watch : Watch) : BaseIO Unit := do
  if ← watch.isWaiting.swap false then leave watch.event

/-- Does something as soon as a file is ready or the time has come. -/
def watch (file : Address) (asked : Address) (time : UInt64) (act : BaseIO Unit) : BaseIO Watch := do
  let isWaiting ← IO.mkRef true
  let event ← enter file asked time
  let action : BaseIO Unit := do
    if ← isWaiting.swap false then
      leave event
      act
  store (eventAction event) (addressOf action)
  return { event, isWaiting }

def watchTime (time : UInt64) (act : BaseIO Unit) : BaseIO Watch := watch noFile 0 time act
def watchFile (file : Address) (direction : Direction) (act : BaseIO Unit) : BaseIO Watch :=
  watch file direction.code forever act

/-- What an action gives, as the promise of it. -/
def promised [Nonempty α] (act : IO α) : IO (IO.Promise (Except IO.Error α)) := do
  let promise ← IO.Promise.new
  promise.resolve (← act.toBaseIO)
  return promise

/-- The loop of libuv always has something to wait for, as its own way to be woken counts. -/
@[export lean_uv_event_loop_alive] def isAlive : BaseIO Bool := pure true

/-- Both options are about the loop's thread: whether it counts its idle time, and whether it blocks a signal. -/
@[export lean_uv_event_loop_configure] def configure (_ : Address) : BaseIO Unit := pure ()

end Runtime.Uv
