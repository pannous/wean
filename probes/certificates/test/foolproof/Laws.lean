/-! Two laws in one file, of which the first is not proven. -/
def twice (n : Nat) : Nat := n + n
axiom trusted : twice 2 = 4
theorem first : twice 2 = 4 := trusted
theorem second : twice 3 = 6 := rfl
theorem claimed : twice 2 = 4 ∧ twice 3 = 6 := ⟨first, second⟩
