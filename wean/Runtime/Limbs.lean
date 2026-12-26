import wean.Runtime.Memory
import wean.Runtime.Scalar

/-!
Arithmetic on rows of 32-bit limbs, the lowest first, whatever the limbs of the objects are. A row is a place and a length; results are new big numbers that
may have zeros on top, which `Runtime/Nat.lean` and `Runtime/Int.lean` take away.
-/

namespace Runtime
open Backend.Layout

@[inline] def low : UInt64 := 0xffffffff
@[inline] def limbBytes : Nat := 4
/-- The bytes of so many limbs. -/
@[inline] def limbRow (count : Address) : Address := count * limbBytes.toAddress
@[inline] def limb (row index : Address) : BaseIO UInt64 := return (← load32 (row + limbRow index)).toUInt64
@[inline] def setLimb (row index : Address) (value : UInt64) : BaseIO Unit := store32 (row + limbRow index) value.toUInt32

/-- A limb of a row that ends before others do. -/
@[inline] def limbOrZero (row count index : Address) : BaseIO UInt64 :=
  if index < count then limb row index else return 0

@[inline] def limbsOf (big : Address) : Address := big.past limbsAt

/-! What an object says of its limbs. With wide addresses it counts them by twos, less than zero for a negative number, so a zero
may stand on top. -/

@[inline] def isBelowZero (said : UInt32) : Bool := said >= 0x80000000
@[inline] def magnitudeOf (said : UInt32) : UInt32 := if isBelowZero said then 0 - said else said

@[inline] def limbCount (big : Address) : BaseIO Address := do
  let said ← load32 (big.past limbCountAt)
  by_width (return said) (do
    let count := (magnitudeOf said).toUInt64 * 2
    return if (← load32 (limbsOf big + limbRow (count - 1))) == 0 then count - 1 else count)

/-- Says how many limbs there are, of a number that is not negative. -/
@[inline] def setLimbCount (big count : Address) : BaseIO Unit :=
  store32 (big.past limbCountAt) (by_width count ((count + 1) >>> 1).toUInt32)

def newBig (count : Address) : BaseIO Address := do
  let count := by_width count ((count + 1) &&& ~~~1)
  let x ← allocate (limbsAt.toAddress + limbRow count) 0 Tag.bigNumber.code.toAddress
  by_width (pure ()) (do
    store32 (x.past limbRoomAt) (count >>> 1).toUInt32
    store64 (x.past limbsPlaceAt) (limbsOf x)
    setLimb (limbsOf x) (count - 1) 0)
  setLimbCount x count
  return x

/-- The length of a row without the zeros on top. -/
partial def trimmed (row count : Address) : BaseIO Address := do
  if count == 0 then return 0
  if (← limb row (count - 1)) != 0 then return count
  trimmed row (count - 1)

/-- 0, 1 or 2: less, equal or greater. Both rows are trimmed. -/
partial def compareLimbs (a n b m : Address) : BaseIO Address := do
  if n != m then return if n < m then 0 else 2
  if n == 0 then return 1
  let (x, y) := (← limb a (n - 1), ← limb b (n - 1))
  if x == y then compareLimbs a (n - 1) b (n - 1) else return if x < y then 0 else 2

partial def addFrom (a n b m to index : Address) (carry : UInt64) : BaseIO Unit := do
  if index == n then setLimb to index carry else
  let sum := (← limb a index) + carry + (← limbOrZero b m index)
  setLimb to index sum
  addFrom a n b m to (index + 1) (sum >>> 32)

/-- The sum, for `m ≤ n`. -/
def addLimbs (a n b m : Address) : BaseIO Address := do
  let result ← newBig (n + 1)
  addFrom a n b m (limbsOf result) 0 0
  return result

partial def subtractFrom (a n b m to index : Address) (borrow : UInt64) : BaseIO Unit := do
  if index == n then return
  let difference := (← limb a index) - borrow - (← limbOrZero b m index)
  setLimb to index difference
  subtractFrom a n b m to (index + 1) (difference >>> 63)

/-- The difference, for a second row that is not larger. -/
def subtractLimbs (a n b m : Address) : BaseIO Address := do
  let result ← newBig n
  subtractFrom a n b m (limbsOf result) 0 0
  return result

/-- Adds the product of a row and a limb to the row at `to`. -/
partial def multiplyRow (a n : Address) (by_ : UInt64) (to index : Address) (carry : UInt64) : BaseIO Unit := do
  if index == n then setLimb to index carry else
  let sum := (← limb a index) * by_ + (← limb to index) + carry
  setLimb to index sum
  multiplyRow a n by_ to (index + 1) (sum >>> 32)

partial def multiplyFrom (a n b m to index : Address) : BaseIO Unit := do
  if index == m then return
  multiplyRow a n (← limb b index) (to + limbRow index) 0 0
  multiplyFrom a n b m to (index + 1)

def multiplyLimbs (a n b m : Address) : BaseIO Address := do
  let result ← newBig (n + m)
  fill (limbsOf result) 0 (limbRow (n + m))
  multiplyFrom a n b m (limbsOf result) 0
  return result

/-- Shifts a row up by less than 32 bits; the bits that leave it are the limb after it. -/
partial def shiftUpFrom (a n : Address) (bits : UInt64) (to index : Address) (carry : UInt64) : BaseIO Unit := do
  if index == n then setLimb to index carry else
  let value := (← limb a index) <<< bits ||| carry
  setLimb to index value
  shiftUpFrom a n bits to (index + 1) (value >>> 32)

/-- Shifts a row down by less than 32 bits. -/
partial def shiftDownFrom (a n : Address) (bits : UInt64) (to index : Address) : BaseIO Unit := do
  if index == n then return
  let above ← limbOrZero a n (index + 1)
  setLimb to index (((above <<< 32) ||| (← limb a index)) >>> bits)
  shiftDownFrom a n bits to (index + 1)

/-- Divides a row by one limb, from the top; gives the remainder. -/
partial def divideByLimb (a index : Address) (by_ : UInt64) (to : Address) (above : UInt64) : BaseIO UInt64 := do
  if index == 0 then return above
  let index := index - 1
  let value := above <<< 32 ||| (← limb a index)
  setLimb to index (value / by_)
  divideByLimb a index by_ to (value % by_)

/-- Takes `digit` times the row `b` away from the row at `a`; gives what is missing on top. -/
partial def takeProduct (a b m : Address) (digit : UInt64) (index : Address) (carry borrow : UInt64) : BaseIO UInt64 := do
  if index == m then
    let difference := (← limb a index) - carry - borrow
    setLimb a index difference
    return difference >>> 63
  let product := digit * (← limb b index) + carry
  let difference := (← limb a index) - (product &&& low) - borrow
  setLimb a index difference
  takeProduct a b m digit (index + 1) (product >>> 32) (difference >>> 63)

partial def addBack (a b m index : Address) (carry : UInt64) : BaseIO Unit := do
  let sum := (← limb a index) + carry
  if index == m then setLimb a index sum else
  let sum := sum + (← limb b index)
  setLimb a index sum
  addBack a b m (index + 1) (sum >>> 32)

/-- Lowers a guessed digit until the first two limbs of the divisor agree with it. -/
partial def betterDigit (digit rest first second next : UInt64) : UInt64 :=
  if digit > low || digit * second > (rest <<< 32 ||| next) then
    let rest := rest + first
    if rest > low then digit - 1 else betterDigit (digit - 1) rest first second next
  else digit

/-- One digit of the quotient after the other, from the top (Knuth's algorithm D): `a` holds the remainder, both rows
are shifted so that the divisor's highest bit is set, and `m` is at least 2. -/
partial def divideFrom (a b m quotient index : Address) : BaseIO Unit := do
  let part := a + limbRow index
  let value := (← limb part m) <<< 32 ||| (← limb part (m - 1))
  let first ← limb b (m - 1)
  let digit := betterDigit (value / first) (value % first) first (← limb b (m - 2)) (← limb part (m - 2))
  let missing ← takeProduct part b m digit 0 0 0
  if missing != 0 then
    addBack part b m 0 0
    setLimb quotient index (digit - 1)
  else setLimb quotient index digit
  if index != 0 then divideFrom a b m quotient (index - 1)

/-- The quotient or the remainder of two trimmed rows, the second not zero and not longer than the first. -/
def divideLimbs (a n b m : Address) (wantsRemainder : Bool) : BaseIO Address := do
  let quotient ← newBig (n - m + 1)
  if m == 1 then
    let remainder ← divideByLimb a n (← limb b 0) (limbsOf quotient) 0
    if !wantsRemainder then return quotient
    release quotient
    let result ← newBig 1
    setLimb (limbsOf result) 0 remainder
    return result
  let bits := (leadingZeros32 (← load32 (b + limbRow (m - 1)))).toUInt64
  let remainder ← newBig (n + 1)
  let divisor ← newBig (m + 1)
  shiftUpFrom a n bits (limbsOf remainder) 0 0
  shiftUpFrom b m bits (limbsOf divisor) 0 0
  divideFrom (limbsOf remainder) (limbsOf divisor) m (limbsOf quotient) (n - m)
  release divisor
  if wantsRemainder then
    release quotient
    shiftDownFrom (limbsOf remainder) (n + 1) bits (limbsOf remainder) 0
    return remainder
  else
    release remainder
    return quotient

end Runtime
