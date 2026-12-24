prelude
import Facts

-- the kernel looks into the proof
example : (both.rec (fun _ _ => 3) : Nat) = 3 := by decide +kernel
example : (below.rec (fun _ _ _ => 5) : Nat) = 5 := by decide +kernel
theorem used (h : True ∧ False) : False ∨ True := swapped h
#print axioms used
#print axioms byExtra
#print swapped
