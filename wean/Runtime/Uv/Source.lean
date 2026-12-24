import wean.Runtime.Uv.Loop

/-!
What comes once or again and again, and is handed out as promises: the common part of libuv's timers and signals for
Lean (lean/src/runtime/uv/timer.cpp and signal.cpp).
-/

namespace Runtime.Uv

inductive Phase where
  | initial | running | finished
deriving Nonempty

structure Source.State (α : Type) where
  phase : Phase := .initial
  /-- The one given out last, unless it was cancelled. -/
  promise : Option (IO.Promise α) := none
  /-- Ends the watch while it runs. -/
  ending : BaseIO Unit := pure ()
deriving Nonempty

structure Source (α : Type) where
  repeating : Bool
  state : IO.Ref (Source.State α)
deriving Nonempty

namespace Source
variable {α : Type} [Nonempty α]

def new (repeating : Bool) : BaseIO (Source α) := return { repeating, state := ← IO.mkRef {} }

/-- Hands out what has come. Who repeats goes on by itself. -/
def come (source : Source α) (value : α) : BaseIO Unit := do
  let state ← source.state.get
  unless source.repeating do source.state.modify ({ · with phase := .finished, ending := pure () })
  if let some promise := state.promise then promise.resolve value

/-- The promise of what comes next; the first one begins the watch, by an action that gives how to end it. -/
def next (source : Source α) (begin_ : IO (BaseIO Unit)) : IO (IO.Promise α) := do
  let state ← source.state.get
  match state.phase, state.promise with
  | .initial, _ =>
    let ending ← begin_
    give { state with phase := .running, ending }
  | .running, some promise =>
    if source.repeating && (← promise.isResolved) then give state else return promise
  | .running, none => if source.repeating then give state else IO.Promise.new
  | .finished, some promise => return promise
  | .finished, none => IO.Promise.new
where
  give (state : State α) : BaseIO (IO.Promise α) := do
    let promise ← IO.Promise.new
    source.state.set { state with promise := some promise }
    return promise

/-- Ends the watch; the promise given out last is never kept. -/
def stop (source : Source α) : BaseIO Unit := do
  let state ← source.state.get
  let phase := match state.phase with
    | .running => .finished
    | other => other
  source.state.set { phase }
  state.ending

/-- Gives up the promise given out last. Who does not repeat can begin again. -/
def cancel (source : Source α) : BaseIO Unit := do
  let state ← source.state.get
  if let (.running, some _) := (state.phase, state.promise) then
    if source.repeating then source.state.set { state with promise := none } else
      source.state.set {}
      state.ending

end Source
end Runtime.Uv
