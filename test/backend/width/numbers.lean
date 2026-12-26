/-! Numbers around the bounds of small ones, of 31, 32, 63 and 64 bits, for programs of either width (test/backend/width.sh). -/

def main : IO Unit := do
  let big := 2^64
  IO.println s!"{big} {big-1} {2^63} {2^63-1} {2^32} {2^31} {2^62+2^62} {(2^40)*(2^40)} {2^100 / 7} {2^100 % 1000007} {(2^63) / 3}"
  for x in [(-1:Int), -5, 2^31, -2^31, 2^31-1, -2^31-1, 2^32, -2^63, 2^63, -2^64, 2^100, -2^100] do
    IO.println s!"{x} {-x} {x+1} {x-1} {x*x} {x*3} {x/7} {x%7} {x.tdiv 7} {x.tmod 7} {x.natAbs} {decide (x < 0)} {x == -(-x)} {x.toNat} {x - x} {x + (2^40:Int)} {x.toInt64} {x.toInt32} {x.toInt8}"
  for x in [0, 1, 2^31, 2^32-1, 2^32, 2^62, 2^63-1, 2^63, 2^64-1, 2^64, 2^96, 2^127] do
    IO.println s!"{x} {x+1} {x-1} {x*x} {x/3} {x%10} {x <<< 3} {x >>> 3} {x >>> 40} {x.log2} {x &&& 0xff00ff00ff00ff00ff} {x ||| 1} {x ^^^ 5} {Nat.gcd x 12} {decide (x < 2^63)} {x == 2^63} {(x : Int)} {-(x : Int)} {x.toUInt64} {x.toUInt32} {x.toUInt8} {x.toUSize} {x.toFloat} {hash x} {Nat.sub x (2^63)}"
  IO.println s!"{(2^40 + 1 : Nat).pred} {Nat.gcd (2^70) (6^40)} {(3:Nat)^50} {(2:Nat)^0} {(-7:Int).toNat} {(2^63 : Nat).toUInt64.toNat} {(5 : UInt32).toNat} {(4000000000 : UInt32)} {(4000000000 : UInt32).toNat + 1} {[(4000000000 : UInt32), 7]} {#[(2^63 : UInt64), 1]} {(1.5 : Float32)}"
