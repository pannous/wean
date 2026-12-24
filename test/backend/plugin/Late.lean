import Lean

/-! A library that is loaded while tasks run, and used by them. -/

open Lean

#eval show IO Unit from do
  let waiting ← IO.Promise.new (α := Environment)
  let tasks ← (List.range 4).mapM fun n => IO.asTask (prio := .dedicated) do
    let some env ← IO.wait waiting.result? | throw (.userError "no environment")
    let adder ← IO.ofExcept (unsafe env.evalConst (Nat → Nat → Nat) {} `Registry.adder)
    return adder n n
  let ending := if System.Platform.isOSX then "dylib" else "so"
  loadDynlib s!".lake/build/lib/libplugins_Registry.{ending}"
  unsafe enableInitializersExecution
  waiting.resolve (← importModules #[{ module := `Registry }] {} (loadExts := true))
  IO.println (repr (← tasks.mapM fun task => do IO.ofExcept (← IO.wait task)))
