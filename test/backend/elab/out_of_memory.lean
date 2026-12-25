/-! No memory can hold so many values: the program ends with a word on it. -/
#eval (Array.emptyWithCapacity (α := Nat) (2 ^ 70)).size
