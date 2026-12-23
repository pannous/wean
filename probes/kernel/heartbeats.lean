import Lean
/-! The least limit of heartbeats under which a kernel accepts a declaration: the steps it counts. Library theorems checked anew by
another name, each try in a task of its own, as a task starts at none. -/
open Lean Meta

def every := 401
def highest := 1 <<< 24

def isAdded (env : Environment) (declaration : Declaration) (limit : Nat) : IO Bool :=
  return (Task.spawn fun _ => (env.addDeclCore limit.toUSize 0 declaration none).toOption.isSome).get

partial def leastBetween (accepts : Nat → IO Bool) (refused accepted : Nat) : IO Nat := do
  if refused + 1 ≥ accepted then return accepted
  let middle := (refused + accepted) / 2
  if ← accepts middle then leastBetween accepts refused middle else leastBetween accepts middle accepted

partial def least (accepts : Nat → IO Bool) (tried : Nat := 1) : IO Nat := do
  if tried ≥ highest then return 0
  if ← accepts tried then leastBetween accepts (tried / 2) tried else least accepts (tried * 2)

def fib : Nat → Nat | 0 => 0 | 1 => 1 | n + 2 => fib (n + 1) + fib n

run_meta
  let env ← getEnv
  let mut place := 0
  for (name, information) in env.constants.map₁.toList.toArray.qsort (·.1.toString < ·.1.toString) do
    if let .thmInfo theorem_ := information then
      place := place + 1
      if place % every == 0 then
        IO.println s!"{← least (isAdded env (.thmDecl { theorem_ with name := `again ++ name }))}\t{name}"
  for (n, value) in [(1, 1), (2, 1), (10, 55), (100, 354224848179261915075)] do
    let type ← mkEq (← mkAppM ``fib #[mkNatLit n]) (mkNatLit value)
    let declaration := .thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl (mkNatLit value) }
    IO.println s!"{← least (isAdded env declaration)}\tfib {n}"
