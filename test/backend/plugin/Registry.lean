module

public import Registry.Basic
public import Std.Data.HashMap
meta import Registry.Basic

public section

namespace Registry

initialize names : IO.Ref (Std.HashMap String Nat) ← do
  add "Registry"
  IO.mkRef {}

def sum : Nat := primes.foldl (· + ·) large
def adder (n : Nat) : Nat → Nat := fun m => n + m + primes.size
