import Lean.Elab.Command
open Lean Elab Command
@[command_elab Lean.Parser.Command.check] def skip : CommandElab := fun _ => pure ()
#check 1
open Lean
