/-! Of no package. -/
initialize Runtime.seen : IO.Ref Nat ← do IO.println "alone"; IO.mkRef 1
@[noinline] def Runtime.word (n : Nat) : Nat := n * 5
@[noinline] def Runtime.isSmall (n : Nat) : Bool := n == 0
