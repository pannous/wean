module

public import Base

/-! Lean writes `pick.congr_simp` into this module, and into the others that do not know of it. -/

@[expose] public def three (p q : Prop) [Decidable p] [Decidable q] (h : p = q) (v : Fin (pick p 1 2)) : Fin (pick q 1 2) := by
  simpa [h] using v
