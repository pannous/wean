def a (x : Nat) : IO Nat := if x == 0 then throw (IO.userError "zero") else pure x
def b (x : Nat) : IO UInt32 := do let y ← try a x catch _ => pure 5; return y.toUInt32
def t : Task Nat := Task.spawn fun _ => 5
