import Lean
/-! What a module file takes in the memory is a number that a file can have. -/
#eval show IO Unit from do
  let size := (← Lean.readModuleData (← Lean.findOLean `Init.Prelude)).2.size
  IO.println (0 < size.toNat && size.toNat < 2 ^ 32)
