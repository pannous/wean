import Lean.Elab.Command
@[command_elab Lean.Parser.Command.open] def skip : Lean.Elab.Command.CommandElab := fun _ => pure ()
namespace A
scoped notation "⟪" => 1
end A
open A
def a := ⟪
