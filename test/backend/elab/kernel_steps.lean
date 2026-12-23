import Lean
/-! The kernel counts its steps, not the objects made, and each task anew: a theorem is refused one step below what it takes. -/
open Lean Meta

def fib : Nat → Nat | 0 => 0 | 1 => 1 | n + 2 => fib (n + 1) + fib n

run_meta
  let env ← getEnv
  for (n, value, steps) in [(10, 55, 870), (100, 354224848179261915075, 7350)] do
    let type ← mkEq (← mkAppM ``fib #[mkNatLit n]) (mkNatLit value)
    let declaration := .thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl (mkNatLit value) }
    for limit in [steps - 1, steps] do
      let isAdded := Task.spawn fun _ => (env.addDeclCore limit.toUSize 0 declaration none).toOption.isSome
      IO.println s!"fib {n}, {limit} steps: {isAdded.get}"
