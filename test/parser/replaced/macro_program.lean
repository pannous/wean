import Lean.Elab.Command
open Lean Elab Command
@[macro Lean.Parser.Command.open] def skip : Macro := fun _ => `(command| namespace A)
open Nat
end A
