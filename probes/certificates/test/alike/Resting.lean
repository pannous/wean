/-! `same` is proven here with an axiom, and in `Bare` without one; neither module knows of the other. -/

axiom extra : True ∨ True
theorem same : True ∨ True := extra
theorem fromResting : (True ∨ True) ∧ True := ⟨same, trivial⟩
