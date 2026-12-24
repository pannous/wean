def double (n : Nat) : Nat := n + n
inductive Even : Nat → Prop
  | zero : Even 0
  | more (n : Nat) : Even n → Even (n + 2)
theorem even_double (n : Nat) : Even (double n) := by
  induction n with
  | zero => exact .zero
  | succ n ih =>
    have : double (n + 1) = double n + 2 := by simp only [double]; omega
    rw [this]
    exact .more _ ih
theorem claimed (n : Nat) : Even (double n) ∧ double 21 = 42 ∧ "ab".length = 2 := ⟨even_double n, by decide, by decide⟩
