import Registry

namespace Runtime

initialize Registry.add "the package's Runtime.Memory"
initialize seen : IO.Ref Nat ← IO.mkRef 5

def refused : Nat := 7
@[noinline] def word (n : Nat) : Nat := n * 3 + refused
@[noinline] def isSmall (n : Nat) : Bool := n < 10
@[noinline] def extend (text : String) : IO String := do
  seen.modify (· + 1)
  return s!"{text} {← seen.get}"

end Runtime
