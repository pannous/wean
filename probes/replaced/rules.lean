import Lean.Elab.Command
open Lean Elab Command
elab_rules : command
  | `(command| namespace $_) => pure ()
namespace A
