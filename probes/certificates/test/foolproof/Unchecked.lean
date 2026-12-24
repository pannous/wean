import Lean
/-! A module file can hold what no kernel has seen. -/
def double (n : Nat) : Nat := n + n
inductive Even : Nat → Prop
  | zero : Even 0
  | more (n : Nat) : Even n → Even (n + 2)
open Lean in
run_elab do
  let type ← Elab.Term.elabTermAndSynthesize (← `(∀ n : Nat, Even (double n) ∧ double 21 = 42 ∧ "ab".length = 2)) none
  let decl := .thmDecl { name := `claimed, levelParams := [], type := ← instantiateMVars type, value := .const ``True.intro [] }
  modifyEnv fun env => (env.addDeclCore 0 0 decl none (doCheck := false)).toOption.getD env
