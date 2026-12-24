/-! A file that imports nothing gives a name of Lean's own program to something else. Lean 4.34.1 evaluates its own compiled
function, not the file's: `native_decide` then proves what is false. The axiom it uses is named by `#print axioms`. -/
def Lean.Json.isNull (n : Nat) : Bool := n == 5
theorem computed : Lean.Json.isNull 5 = false := by native_decide
theorem defined : Lean.Json.isNull 5 = true := rfl
theorem absurd_ : False := Bool.noConfusion (computed.symm.trans defined)
#print axioms absurd_
