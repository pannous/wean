/-! What the reader wants to know, in their own words. -/
def double (n : Nat) : Nat := n + n
inductive Even : Nat → Prop
  | zero : Even 0
  | more (n : Nat) : Even n → Even (n + 2)
theorem claimed (n : Nat) : Even (double n) ∧ double 21 = 42 ∧ "ab".length = 2 := sorry
