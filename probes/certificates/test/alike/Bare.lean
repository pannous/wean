/-! `same` is proven here without an axiom, and in `Resting` with one; neither module knows of the other. -/

theorem same : True ∨ True := .inl trivial
theorem fromBare : True ∧ (True ∨ True) := ⟨trivial, same⟩
