import Lean
/-! The objects a kernel makes to check a declaration, its heartbeats: library theorems checked anew by another name. -/
open Lean Meta

def every := 401

def beatsOf (env : Environment) (declaration : Declaration) : IO (Nat × Bool) := do
  let before ← IO.getNumHeartbeats
  let made := env.addDeclCore 0 0 declaration none
  let isAdded := made.toOption.isSome
  return ((← IO.getNumHeartbeats) - before, isAdded)

def fib : Nat → Nat | 0 => 0 | 1 => 1 | n + 2 => fib (n + 1) + fib n

run_meta
  let env ← getEnv
  let mut place := 0
  for (name, information) in env.constants.map₁.toList.toArray.qsort (·.1.toString < ·.1.toString) do
    if let .thmInfo theorem_ := information then
      place := place + 1
      if place % every == 0 then
        let (beats, isAdded) ← beatsOf env (.thmDecl { theorem_ with name := `again ++ name })
        IO.println s!"{beats}\t{isAdded}\t{name}"
  for (n, value) in [(100, 354224848179261915075), (10000, 100000)] do
    let type ← mkEq (← mkAppM ``fib #[mkNatLit n]) (mkNatLit value)
    let (beats, isAdded) ← beatsOf env (.thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl (mkNatLit value) })
    IO.println s!"{beats}\t{isAdded}\tfib {n}"
