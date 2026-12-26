import Lower.Values
import Lean

open Lean Lower

/-- An attribute, whose entries the modules that use it hold. -/
initialize marked : TagAttribute ← registerTagAttribute `marked "a mark"

@[simp] theorem Lower.half_twice (n : Nat) : twice n / 2 = n := by simp only [twice]; omega
axiom Lower.assumed : twice 3 = 6
macro "lowest" : term => `(large)
