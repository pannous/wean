import Exported
/-! No square is twice another: written by hand, for no tactic finds it. -/
theorem descent : ∀ n m : Nat, n * n = 2 * (m * m) → n = 0 := by
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro m h
    have even : n % 2 = 0 := by
      rcases Nat.mod_two_eq_zero_or_one n with e | e
      · exact e
      · have : n * n % 2 = 1 := by rw [Nat.mul_mod, e]
        omega
    obtain ⟨k, rfl⟩ : ∃ k, n = 2 * k := ⟨n / 2, by omega⟩
    have h' : m * m = 2 * (k * k) := by
      have : 2 * k * (2 * k) = 4 * (k * k) := by rw [Nat.mul_mul_mul_comm]
      omega
    rcases Nat.eq_zero_or_pos k with z | p
    · omega
    · have small : m < 2 * k := by
        rcases Nat.lt_or_ge m (2 * k) with l | l
        · exact l
        · have a := Nat.mul_le_mul l l
          have b : 2 * k * (2 * k) = 4 * (k * k) := by rw [Nat.mul_mul_mul_comm]
          have : 0 < k * k := Nat.mul_pos p p
          omega
      have z := ih m small k h'
      subst z
      have : 0 < k * k := Nat.mul_pos p p
      omega
