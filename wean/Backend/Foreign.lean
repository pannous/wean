import Lean.Compiler.IR.Basic

/-!
Which functions that a package brings as compiled C can be called. They know numbers only: Lean's objects lie here otherwise
than C's `lean.h` says. The emitter and the interpreter of the runtime share this file.
-/

namespace Backend
open Lean.IR

/-- `void` and `erased` are not there when the program runs. -/
def exists? : IRType → Bool
  | .void | .erased => false
  | _ => true

namespace Foreign

def isFloat (type : IRType) : Bool := type matches .float | .float32

/-- As many as the host gives in registers, of whole numbers and of floats each. -/
def mostNumbers : Nat := 8

/-- What stands against a call, from the types that are there when the program runs. -/
def refusal? (parameters : Array IRType) (result : IRType) : Option String :=
  let (floats, whole) := parameters.partition isFloat
  if !(parameters.push result).all (·.isScalar) then
    some "a function of C on objects of Lean, which wean has only for its own"
  else if max floats.size whole.size > mostNumbers then
    some s!"a function of C with more than {mostNumbers} numbers of a kind"
  else none

end Foreign
end Backend
