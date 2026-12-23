import Lean
/-! The kernel gives up on a true theorem where its work goes beyond the heartbeats allowed, and only there. -/
open Lean Meta

def fib : Nat → Nat | 0 => 0 | 1 => 1 | n + 2 => fib (n + 1) + fib n

run_meta
  let value := mkNatLit 354224848179261915075
  let type ← mkEq (← mkAppM ``fib #[mkNatLit 100]) value
  let declaration := .thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl value }
  for limit in [0, 5000, 10000000] do
    IO.println <| match (← getEnv).addDeclCore limit 0 declaration none with
      | .error .deterministicTimeout => s!"{limit}: timeout"
      | .error _ => s!"{limit}: another error"
      | .ok _ => s!"{limit}: added"
