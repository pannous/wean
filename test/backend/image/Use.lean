import Upper

#eval lowest + upper
#eval (Lower.negative, Lower.words)
example (n : Nat) : Lower.twice n / 2 = n := by simp
example : Lower.twice 5 = 11 := by simp [Lower.twice]
#print Lower.twice_eq
#print axioms byAssumed
#eval show Lean.CoreM Unit from do Lean.logInfo m!"{marked.hasTag (← Lean.getEnv) `upper}"
#print axioms upper_eq
