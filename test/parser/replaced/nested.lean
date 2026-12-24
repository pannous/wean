import Lean.Elab.Command
open Lean Elab Command
namespace Lean
elab "quiet!" _c:command : command => pure ()
end Lean
quiet! def a := 1
quiet! quiet! namespace A
def b := 1
