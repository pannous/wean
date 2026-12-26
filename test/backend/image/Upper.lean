import Lower

@[marked] def upper : Nat := Lower.twice 21
theorem upper_eq : upper / 2 = 21 := by simp [upper]
theorem byAssumed : Lower.twice 3 = 6 := Lower.assumed
