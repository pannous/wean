module

import Registry.Basic
import Lean.Environment

/-! A program that is a `module` starts with what its modules initialize for it; what they initialize for the compiler
(`meta initialize`) runs when it loads them as the compiler does. -/

initialize IO.println "Phases"
meta initialize IO.println "Phases, for the compiler"

open Lean

public def main : IO Unit := do
  IO.println s!"started with {(← Registry.entries.get).size} entries"
  initSearchPath (← findSysroot)
  for module in [`Registry.Basic, `Phases] do
    unsafe enableInitializersExecution
    let env ← importModules #[{ module }] {} (loadExts := true)
    IO.println s!"{module} is there: {(env.getModuleIdx? module).isSome}"
  IO.println s!"{(← Registry.entries.get).size} entries"
