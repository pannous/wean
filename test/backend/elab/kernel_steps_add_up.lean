import Lean
/-! Within a task the kernel's steps add up, from one declaration to the next, through all parts of an inductive type, and with what
is asked without a limit: each time the limit named is the least that all of it fits in. -/
open Lean Meta

def fib : Nat → Nat | 0 => 0 | 1 => 1 | n + 2 => fib (n + 1) + fib n

inductive Tree (α : Type) where
  | leaf (value : α)
  | node (children : List (Tree α)) (weights : Array (Nat × Tree α))

/-- The least number that does, up to a million. -/
def least (isEnough : Nat → Bool) : Nat := Id.run do
  let mut (refused, accepted) := (0, 1000000)
  while refused + 1 < accepted do
    let middle := (refused + accepted) / 2
    if isEnough middle then accepted := middle else refused := middle
  return accepted

def renamed : Expr → Option Expr
  | .const ``Tree levels => some (.const `Copy levels)
  | _ => none

run_meta
  let env ← getEnv
  let type ← mkEq (← mkAppM ``fib #[mkNatLit 10]) (mkNatLit 55)
  let theorem_ (name : Name) : Declaration := .thmDecl { name, levelParams := [], type, value := mkApp2 (.const ``Eq.refl [1]) (.const ``Nat []) (mkNatLit 55) }
  let tree ← getConstInfoInduct ``Tree
  let constructors ← tree.ctors.mapM fun name => return { name := name.replacePrefix ``Tree `Copy, type := (← getConstInfo name).type.replace renamed }
  let copy : Declaration := .inductDecl [] 1 [{ name := `Copy, type := tree.type, ctors := constructors }] false
  let adds (declarations : List Declaration) (before : Environment → Bool := fun _ => true) (limit : Nat) : Bool :=
    (Task.spawn fun _ => before env && (declarations.foldlM (fun (env : Environment) declaration => env.addDeclCore limit.toUSize 0 declaration none) env).toOption.isSome).get
  IO.println s!"a theorem: {least (adds [theorem_ `a])}"
  IO.println s!"two: {least (adds [theorem_ `a, theorem_ `b])}"
  IO.println s!"three: {least (adds [theorem_ `a, theorem_ `b, theorem_ `c])}"
  IO.println s!"a nested type: {least (adds [copy])}"
  IO.println s!"a theorem and the type: {least (adds [theorem_ `a, copy])}"
  let asks (env : Environment) := (Kernel.whnf env {} type.appFn!.appArg!).toOption.isSome
  IO.println s!"a theorem after a question: {least (adds [theorem_ `a] asks)}"
  -- what is refused has taken its steps too
  let fails (limit : Nat) (env : Environment) := (env.addDeclCore limit.toUSize 0 (theorem_ `a) none).toOption.isNone
  IO.println s!"a theorem after one refused at 100: {least (adds [theorem_ `b] (fails 100))}"
