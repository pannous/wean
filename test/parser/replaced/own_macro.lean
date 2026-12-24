import Lean.Elab.Command
open Lean
macro_rules | `(command| open Nat) => `(command| local notation "⟪" => 1)
open Nat
def a := ⟪
