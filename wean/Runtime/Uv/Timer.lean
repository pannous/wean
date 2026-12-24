import wean.Runtime.Uv.Source

/-! Timers after lean/src/runtime/uv/timer.cpp. One that repeats comes the first time at once. -/

namespace Runtime.Uv

structure Timer where
  timeout : UInt64
  source : Source Unit
  watch : IO.Ref (Option Watch)
deriving Nonempty

namespace Timer

def rest (timer : Timer) : BaseIO Unit := do
  if let some watch := ← timer.watch.swap none then watch.stop

partial def startIn (timer : Timer) (milliseconds : UInt64) : BaseIO Unit := do
  timer.rest
  timer.watch.set <| some <| ← watchTime (← timeIn milliseconds) do
    timer.watch.set none
    if timer.source.repeating && timer.timeout != 0 then startIn timer timer.timeout
    timer.source.come ()

@[export lean_uv_timer_mk]
def new (timeout : UInt64) (repeating : Bool) : IO Timer :=
  return { timeout, source := ← Source.new repeating, watch := ← IO.mkRef none }

@[export lean_uv_timer_next]
def next (timer : Address) : IO (IO.Promise Unit) := do
  let timer : Timer ← borrowed timer
  timer.source.next do
    timer.startIn (if timer.source.repeating then 0 else timer.timeout)
    return timer.rest

@[export lean_uv_timer_reset]
def reset (timer : Address) : IO Unit := do
  let timer : Timer ← borrowed timer
  if let .running := (← timer.source.state.get).phase then timer.startIn timer.timeout

@[export lean_uv_timer_stop] def stop (timer : Address) : IO Unit := do (← borrowed (α := Timer) timer).source.stop
@[export lean_uv_timer_cancel] def cancel (timer : Address) : IO Unit := do (← borrowed (α := Timer) timer).source.cancel

end Timer
end Runtime.Uv
