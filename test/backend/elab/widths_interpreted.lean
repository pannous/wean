/-! Each width's own conversions, called by interpreted code by their names. -/
#eval (3 : UInt8).toBitVec
#eval (3 : UInt16).toBitVec
#eval (3 : UInt32).toBitVec
#eval (3 : UInt64).toBitVec
#eval (3 : USize).toBitVec.toNat
#eval (3 : UInt16).toFin
#eval (-3 : Int8).toBitVec
#eval (-3 : Int16).toBitVec
#eval (-3 : Int32).toBitVec
#eval (-3 : Int64).toBitVec
