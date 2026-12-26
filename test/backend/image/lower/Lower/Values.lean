module

public section
/-! One value of each kind that a module file may hold. -/

namespace Lower
def large : Nat := 2 ^ 200 + 1
def negative : Int := -(2 ^ 90)
def words : List String := ["γ", "", "two words"]
@[expose] def twice (n : Nat) : Nat := n + n
theorem twice_eq (n : Nat) : twice n = 2 * n := by simp only [twice]; omega
end Lower
