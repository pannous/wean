import wean.Runtime.Terms.Shared
import Lean.Data.Options

/-!
What Lean's command line asks of its build (`lean/src/Lean/Shell.lean`).
-/

namespace Runtime.Shell
open Runtime.Terms (lent)

/-- The one that stands for bytes that are no character. -/
def replacement : Char := '\uFFFD'

def isContinuation (byte : UInt8) : Bool := byte &&& 0xc0 == 0x80

partial def decodeFrom (bytes : ByteArray) (at_ : Nat) (text : String) : String :=
  if at_ >= bytes.size then text else
  match bytes.utf8DecodeChar? at_ with
  | some char => decodeFrom bytes (at_ + char.utf8Size) (text.push char)
  | none => decodeFrom bytes (pastContinuations (at_ + 1)) (text.push replacement)
where
  pastContinuations (at_ : Nat) : Nat :=
    if at_ < bytes.size && isContinuation bytes[at_]! then pastContinuations (at_ + 1) else at_

@[export lean_decode_lossy_utf8]
def decode (bytes : Address) : BaseIO String := do
  let bytes : ByteArray ← lent bytes
  return (String.fromUTF8? bytes).getD (decodeFrom bytes 0 "")

/-- Options that a build sets whatever the command line says. -/
@[export lean_internal_get_option_overrides] def optionOverrides (_ : Unit) : Lean.Options := {}

@[export lean_init_llvm] def startLLVM : IO Unit := throw (.userError "there is no LLVM in this build")

end Runtime.Shell
