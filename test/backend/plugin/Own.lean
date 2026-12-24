/-! Names that a loaded library has too, which this file does not import, are the file's own. -/
def Registry.large : Nat := 5
def Registry.sum (n : Nat) : Nat := n + 41
@[noinline] def Registry.twice (f : Nat → Nat) (n : Nat) : Nat := f n
#eval (Registry.large, Registry.sum 1, Registry.twice (· + 1) 1)
theorem five : Registry.large = 5 := by native_decide
