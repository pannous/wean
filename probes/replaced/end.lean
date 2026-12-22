import Lean.Elab.Command
@[local command_elab Lean.Parser.Command.end] def keep : Lean.Elab.Command.CommandElab := fun _ => pure ()
section
local notation "⟪" => 1
end
def a := ⟪
