import Lean.Elab.Command
open Lean Elab Command
elab_rules (kind := Lean.Parser.Command.section) : command | _ => pure ()
section
