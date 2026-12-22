import Lean.Elab.Command
class abbrev Both (α : Type) := Add α, Mul α
namespace Lean.Elab
open Meta Command
meta def implicitBinderF := Parser.Term.implicitBinder
def braces (name : Ident) : TermElabM Syntax := `(implicitBinderF| { $name })
