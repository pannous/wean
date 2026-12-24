import wean.Kernel.State

/-!
The functions on numerals that Lean's kernel computes itself, by their name alone, and the limits it sets to them
(lean/src/kernel/type_checker.cpp `reduce_nat`).
-/

namespace Kernel
open Lean (Name)

def usualMostBytes := 128 * 1024 * 1024
def mostBytesVariable := "LEAN_NAT_MAX_SIZE"
/-- The size of the greatest numeral, which Lean lets the environment set. -/
initialize mostBytes : Nat ← return (← IO.getEnv mostBytesVariable).bind String.toNat? |>.getD usualMostBytes
def wordBytes := 8
def wordBits := 64
/-- What an exponent, a shift and a field's place have to fit in. -/
def mostCount := 2 ^ 32 - 1

/-- Each spelled as in Lean's `Nat`. -/
inductive NatOperation where
  | add | sub | mul | pow | gcd | mod | div | beq | ble | land | lor | xor | shiftLeft | shiftRight

def NatOperation.named? : Name → Option NatOperation
  | .str (.str .anonymous "Nat") operation => match operation with
    | "add" => some .add
    | "sub" => some .sub
    | "mul" => some .mul
    | "pow" => some .pow
    | "gcd" => some .gcd
    | "mod" => some .mod
    | "div" => some .div
    | "beq" => some .beq
    | "ble" => some .ble
    | "land" => some .land
    | "lor" => some .lor
    | "xor" => some .xor
    | "shiftLeft" => some .shiftLeft
    | "shiftRight" => some .shiftRight
    | _ => none
  | _ => none

def sizeInBytes (value : Nat) : Nat := (value.log2 / wordBits + 1) * wordBytes

def refuseSize (what : String) : KernelM α :=
  refuse s!"the kernel refused {what}; increase the {mostBytesVariable} environment variable to allow it"

def refuseLarge (bytes : Nat) : KernelM Unit := do
  if bytes > mostBytes then refuseSize "a `Nat` numeral because its size exceeds the maximum"

/-- The numeral, unless it is too large. -/
def sized (value : Nat) : KernelM Term := do
  refuseLarge (sizeInBytes value)
  natural value

def refuseCount (count : Nat) (operation : String) : KernelM Unit := do
  if count > mostCount then
    refuse s!"the kernel refused to evaluate `{operation}` because its second argument does not fit in a 32-bit unsigned integer"

def power (base exponent : Nat) : KernelM Term := do
  refuseCount exponent "Nat.pow"
  if base > 1 && sizeInBytes base * exponent > mostBytes then
    refuseSize "to evaluate `Nat.pow` because the result would exceed the maximum numeral size"
  natural (base ^ exponent)

def shiftedLeft (value count : Nat) : KernelM Term := do
  if value == 0 then return ← natural 0
  refuseCount count "Nat.shiftLeft"
  refuseLarge (sizeInBytes value + count / 8 + 1)
  natural (value <<< count)

def truth (holds : Bool) : KernelM Term := plain (if holds then `Bool.true else `Bool.false)

def NatOperation.computed (operation : NatOperation) (left right : Nat) : KernelM Term :=
  match operation with
  | add => sized (left + right)
  | sub => natural (left - right)
  | mul => sized (left * right)
  | pow => power left right
  | gcd => natural (left.gcd right)
  | mod => natural (left % right)
  | div => natural (left / right)
  | beq => truth (left == right)
  | ble => truth (left ≤ right)
  | land => natural (left &&& right)
  | lor => natural (left ||| right)
  | xor => natural (left ^^^ right)
  | shiftLeft => shiftedLeft left right
  | shiftRight => natural (left >>> right)

/-- The value of a numeral, `Nat.zero` too. -/
def Term.numeral? (term : Term) : Option Nat :=
  match term.form with
  | .natural value => some value
  | _ => if term.isPlain `Nat.zero then some 0 else none

/-- The numeral before this one, or what a `Nat.succ` is of. -/
def predecessor? (term : Term) : KernelM (Option Term) :=
  match term.form with
  | .natural (value + 1) => natural value
  | .apply function argument => return if function.isPlain `Nat.succ then some argument else none
  | _ => return none

def naturalAsConstructor (value : Nat) : KernelM Term := do
  match value with
  | 0 => plain `Nat.zero
  | value + 1 => apply (← plain `Nat.succ) (← natural value)

/-- `String.ofList` of the text's characters. -/
def textAsConstructor (value : String) : KernelM Term := do
  let character ← plain `Char
  let ofCharacters (name : Name) : KernelM Term := do apply (← make (.constant name [.zero])) character
  let one ← ofCharacters `List.cons
  let characters ← value.toList.foldrM (init := ← ofCharacters `List.nil) fun letter rest => do
    apply (← apply one (← apply (← plain `Char.ofNat) (← natural letter.toNat))) rest
  apply (← plain `String.ofList) characters

end Kernel
