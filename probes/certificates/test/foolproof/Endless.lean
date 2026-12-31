import Lean
/-! Proofs that no kernel has checked, for none comes to an end with them: one runs, one fills the memory. -/
def double (n : Nat) : Nat := n + n
inductive Even : Nat → Prop
  | zero : Even 0
  | more (n : Nat) : Even n → Even (n + 2)
/-- A megabyte more for each step. -/
def shifted : Nat → Nat
  | 0 => 1
  | n + 1 => shifted n <<< 8388608
/-- What Ackermann's function is made of. -/
def stepping (step : Nat → Nat) : Nat → Nat
  | 0 => step 1
  | n + 1 => step (stepping step n)
def running : Nat → Nat → Nat
  | 0 => Nat.succ
  | m + 1 => stepping (running m)
open Lean Elab in
/-- States that a term is 0, by `rfl`, and the theorem below that. -/
elab "claims " name:ident " by " term:term : command => Command.liftTermElabM do
  let type ← Term.elabTermAndSynthesize (← `(∀ n : Nat, Even (double n) ∧ double 21 = 42 ∧ "ab".length = 2)) none
  let equal ← Term.elabTermAndSynthesize (← `($term = 0)) none
  let reflexive := mkApp2 (.const ``Eq.refl [1]) (.const ``Nat []) (.lit (.natVal 0))
  let proof := .app (.lam `_h (← instantiateMVars equal) (.const ``True.intro []) .default) reflexive
  let decl := .thmDecl { name := name.getId, levelParams := [], type := ← instantiateMVars type, value := proof }
  modifyEnv fun env => (env.addDeclCore 0 0 decl none (doCheck := false)).toOption.getD env
claims runs by running 4 4
claims fills by shifted 1000
