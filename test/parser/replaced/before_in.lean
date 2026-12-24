import Lean.Elab.Command
open Lean Elab Command
elab "quiet!" _c:command : command => pure ()
quiet! open Nat in local notation "⟪" => 1
def b := ⟪
