module

@[expose] public def pick (p : Prop) [Decidable p] (a b : Nat) : Nat := if p then a else b
