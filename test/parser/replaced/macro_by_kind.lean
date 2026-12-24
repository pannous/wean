import Lean.Elab.Command
open Lean
macro_rules (kind := Lean.Parser.Command.open) | _ => `(command| namespace A)
open Nat
end A
