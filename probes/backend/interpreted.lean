syntax "twice " term : term
macro_rules | `(twice $x) => `($x + $x)
example : twice 3 = 6 := rfl
#eval twice 21
def fib : Nat → Nat | 0 => 0 | 1 => 1 | n+2 => fib n + fib (n+1)
#eval fib 20
#eval (List.range 10).map fun x => x * x
#eval s!"{(1.5 : Float) * 2} {(7 : UInt8) - 9} {'a'.toNat} {(2:UInt64)^40}"
structure Point where (x y : Nat) deriving Repr
#eval ({ x := 1, y := 2 } : Point)
theorem t (a b : Nat) (h : a = b) : b = a := by omega
macro "mine" : tactic => `(tactic| first | rfl | omega)
example (a b : Nat) : a + b = b + a := by mine
#print axioms t
example : 1 = 2 := by decide
