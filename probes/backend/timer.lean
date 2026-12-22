import Std.Internal.UV.Timer
import Std.Internal.UV.Loop
open Std.Internal.UV

/-! Timers: once and again, put off, stopped and given up, and a program that ends while one is running. -/

def milliseconds (act : IO Unit) : IO Nat := do
  let start ← IO.monoMsNow
  act
  return (← IO.monoMsNow) - start

def wait (promise : IO.Promise Unit) : IO String := do
  return if (← IO.wait promise.result?).isSome then "kept" else "given up"

def main : IO Unit := do
  let once ← Timer.mk 50 false
  let took ← milliseconds do IO.println (← wait (← once.next))
  IO.println s!"after 50: {took ≥ 49 && took < 150}"
  IO.println s!"again at once: {← wait (← once.next)}"

  let ticks ← Timer.mk 30 true
  let took ← milliseconds do for _ in [0:4] do discard <| wait (← ticks.next)
  IO.println s!"four ticks take three times 30: {took ≥ 85 && took < 250}"
  let open_ := (← ticks.next).result?
  ticks.stop
  IO.println s!"stopped: {(← IO.wait open_).isSome}"

  let late ← Timer.mk 60 false
  let promise ← late.next
  let took ← milliseconds do
    IO.sleep 40
    late.reset
    discard <| wait promise
  IO.println s!"put off: {took ≥ 95 && took < 250}"

  let given ← Timer.mk 20 false
  let first := (← given.next).result?
  given.cancel
  IO.println s!"cancelled: {(← IO.wait first).isSome}, then {← wait (← given.next)}"

  let order ← IO.mkRef #[]
  let mut tasks := #[]
  for time in [40, 10, 30, 20] do
    let timer ← Timer.mk time.toUInt64 false
    let promise ← timer.next
    tasks := tasks.push (← IO.mapTask (t := promise.result?) fun _ => order.modify (·.push time))
  for task in tasks do discard <| IO.wait task
  IO.println s!"{← order.get}, alive {← Loop.alive}"

  let endless ← Timer.mk 100000 false
  let _ ← IO.mapTask (t := (← endless.next).result?) fun _ => IO.println "never"
  IO.println "end"
