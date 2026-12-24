import Lean.Elab.Command
open Lean Elab Command
@[command_elab Lean.guardMsgsCmd] def skip : CommandElab := fun _ => pure ()
#guard_msgs in local notation "⟪" => 1
def a := ⟪
