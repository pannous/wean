import wean.Backend.Layout
import wean.Backend.Pattern

/-!
What an address is in the code that is emitted: its type, how it is written as a number, loaded, stored and computed with, for
the width of the program (`Target`). Pointers and small numbers are addresses too. Whatever else is a number of 32 bits, a place
in the table of functions, a tag, a truth value or a `UInt32`, is one with either width, and here is the way between the two.
-/

namespace Backend.Address
open Wasm Layout
variable [Target]

def type : ValueType := match Target.width with | .narrow => .i32 | .wide => .i64

def constant (value : Nat) : Instruction := type.number value

/-- An instruction of the text format, by its name behind the type: `add`, `shr_u`. -/
def operation (name : String) : Instruction := named s!"{type.name}.{name}"

/-- Loads and stores what lies so far behind an address. -/
def load (offset : Nat) : Instruction := onMemory s!"{type.name}.load" offset
def store (offset : Nat) : Instruction := onMemory s!"{type.name}.store" offset

/-- An address becomes a number of 32 bits, which are its lower ones. -/
def toNumber : Code := match Target.width with | .narrow => #[] | .wide => #[named "i32.wrap_i64"]
def ofNumber : Code := match Target.width with | .narrow => #[] | .wide => #[named "i64.extend_i32_u"]

/-! ## Values: a pointer, or a small number behind a set bit -/

def small (value : Nat) : Instruction := constant (2 * value + 1)

/-- What stands for a value that does not exist. -/
def nothing : Instruction := small 0

/-- Whether a value is a small number. -/
def isSmall (x : Instruction) : Code := #[x] ++ toNumber ++ #[.constI32 1, named "i32.and"]

/-- Of a number that has at most 32 bits. -/
def unboxed (x : Instruction) : Code := #[x, constant 1, operation "shr_u"] ++ toNumber
def boxed (x : Instruction) : Code := #[x] ++ ofNumber ++ #[constant 1, operation "shl", constant 1, operation "or"]

/-! ## Fields -/

def fieldAt (index : Nat) : Nat := fieldsAt + index * wordBytes
def loadField (index : Nat) : Instruction := load (fieldAt index)
def storeField (index : Nat) : Instruction := store (fieldAt index)

/-! What is no object stands behind the fields: first the numbers of type `USize`, then the smaller ones. Its place is told as
if a field and a `USize` took the same room; where they do not, how many of the two are fields the object says. -/

/-- To this address, `scalarAt` is added. -/
def scalarBase (x : Instruction) : Code :=
  if wordBytes == usizeBytes then #[x] else
  #[x, x, onMemory "i32.load8_u" otherAt] ++ ofNumber ++ #[constant (usizeBytes - wordBytes).log2, operation "shl", operation "sub"]
def scalarAt (words offset : Nat) : Nat := fieldsAt + words * usizeBytes + offset

end Backend.Address
