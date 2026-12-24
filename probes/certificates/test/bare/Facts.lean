prelude
import Init.WF

theorem swapped {a b : Prop} (h : a ∧ b) : b ∨ a := Or.inl h.2
theorem below : Acc (fun _ _ : Nat => False) 0 := ⟨_, fun _ h => h.elim⟩
theorem both : True ∧ True := ⟨trivial, trivial⟩
axiom extra : 1 = 2
theorem byExtra : 2 = 1 := extra.symm
