module

public section

namespace Registry

initialize entries : IO.Ref (Array String) ← IO.mkRef #["the first"]

def add (entry : String) : IO Unit := do
  entries.modify (·.push entry)
  IO.println s!"{entry} is entry {(← entries.get).size}"

initialize add "Basic"
meta initialize IO.println "Basic, for the compiler"
builtin_initialize add "Basic, built in"

/-- A number too large for a word, and one computed once. -/
def large : Nat := 2 ^ 100 + 1
def primes : Array Nat := (Array.range 2000).filter fun n => n > 1 && (List.range n).all fun d => d < 2 || n % d != 0

@[noinline] def twice (f : Nat → Nat) (n : Nat) : Nat := f (f n)

partial def fibonacci (n : UInt64) : UInt64 := if n < 2 then n else fibonacci (n - 1) + fibonacci (n - 2)
