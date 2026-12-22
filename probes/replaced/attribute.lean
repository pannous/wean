import Lean.Elab.Command
open Lean Elab Command Parser.Command
def skip : CommandElab := fun _ => pure ()
attribute [command_elab «open»] skip
open Lean
