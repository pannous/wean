import Lean
open Lean Meta Elab
open Lean.Grind
/-- The same variable as another object. -/
@[noinline] def again (e : Expr) : Expr := if let .fvar id := e then .fvar ⟨id.name⟩ else e
elab "look" : tactic => Tactic.withMainContext do
  for d in ← getLCtx do
    if d.isLet || d.isAuxDecl then continue
    let x := mkFVar ⟨d.fvarId.name⟩
    let y := mkFVar ⟨d.fvarId.name⟩
    IO.println s!"{d.userName} {(Kernel.isDefEq (← getEnv) (← getLCtx) x y).toOption}"
example (α : Type) (a : α) (h : a = a) : a = a := by look; rfl
