import wean.Runtime.Nat

/-!
Integers: small ones lie in 31 bits with their sign, or in 32 if addresses are wide, as Lean has them; larger ones as limbs with
the sign beside. Every number has one form only. The arguments stay the caller's.
-/

namespace Runtime
open Backend.Layout

instruction halfOfNarrow : UInt32 → UInt32 := "i32.const 1 i32.shr_s"
instruction signSpread : UInt64 → UInt64 := "i64.extend32_s"
instruction lessSigned : Address Address → Bool := "address.lt_s"
instruction quotientSigned : Address Address → Address := "address.div_s"
instruction remainderSigned : Address Address → Address := "address.rem_s"

/-- Small integers are from `-smallHalf` on and below `smallHalf`. -/
@[inline] def smallHalf : Address := by_width smallLimit.toAddress 0x80000000

/-- The value of a small integer, with its sign spread over the address. -/
@[inline] def halfSigned (x : Address) : Address := by_width (halfOfNarrow x) (signSpread (smallValue x))
/-- The small integer of a value: with wide addresses the 32 bits above its own are zero. -/
@[inline] def smallInt (value : Address) : Address := small (by_width value (value &&& low))

/-- What a big number's `other` says. In Lean's module files a negative integer of 32 bits lies as the natural number with
the same bits, and nothing there tells which of them it is: made from there, the number is both, and has the integer's
magnitude behind its own limb. With wide addresses such a number is a small one, and the count of the limbs has the sign. -/
inductive Sign where
  | natural | negative | positive | either

@[inline] def Sign.code (sign : Sign) : Address := sign.ctorIdx.toAddress
@[inline] def isSign (other : Address) (sign : Sign) : Bool := other == sign.code

@[inline] def isNegativeWord (value : Address) : Bool := value >= by_width 0x80000000 0x8000000000000000
@[inline] def negated (value : Address) : Address := 0 - value

def isNegative (x : Address) : BaseIO Bool :=
  if isSmall x then return isNegativeWord (by_width x (halfSigned x)) else by_width (do
    let other ← otherOf x
    return isSign other .negative || isSign other .either)
    (return isBelowZero (← load32 (x.past limbCountAt)))

def setSign (big : Address) (negative : Bool) : BaseIO Unit :=
  by_width (store8 (big.past otherAt) (if negative then Sign.negative.code else Sign.positive.code)) (do
    let count := magnitudeOf (← load32 (big.past limbCountAt))
    store32 (big.past limbCountAt) (if negative then 0 - count else count))

/-- The integer of an object's limbs, which may have zeros on top. -/
def intOf (big : Address) (negative : Bool) : BaseIO Address := do
  let row := limbsOf big
  let count ← trimmed row (← limbCount big)
  if count <= 1 then
    let value ← if count == 0 then pure 0 else do pure (← load32 row).toAddress
    if value < smallHalf || (negative && value == smallHalf) then
      release big
      return smallInt (if negative then negated value else value)
  setLimbCount big count
  setSign big negative
  return big

/-- The integer whose bits with sign these are. -/
def intOfWord (value : Address) : BaseIO Address := do
  if value + smallHalf < smallHalf + smallHalf then return smallInt value
  let big ← newBig wordLimbs.toAddress
  let negative := isNegativeWord value
  store (limbsOf big) (if negative then negated value else value)
  setSign big negative
  return big

def intOfLong (value : UInt64) : BaseIO Address := do
  let big ← newBig 2
  let negative := value >>> 63 != 0
  store64 (limbsOf big) (if negative then 0 - value else value)
  intOf big negative

/-- The limbs without the sign. -/
@[inline] def magnitude (x place : Address) : BaseIO Address := do
  if !isSmall x then
    let isEither ← by_width (return isSign (← otherOf x) .either) (pure false)
    return if isEither then limbsOf x + limbRow 1 else limbsOf x
  let value := halfSigned x
  store place (if isNegativeWord value then negated value else value)
  return place

@[export lean_nat_to_int]
def intOfNat (n : Address) : BaseIO Address := do
  if ← by_width (pure (isSmall n) <||> return isSign (← otherOf n) .positive)
    (pure (!isSmall n || smallValue n < smallHalf)) then return n
  if ← by_width (pure false) (pure true) then return ← intOfWord (smallValue n)
  let count ← limbCount n
  let big ← newBig count
  copy (limbsOf big) (limbsOf n) (limbRow count)
  setSign big false
  drop n
  return big

/-- The magnitude as an integer with a given sign. -/
def withSign (x : Address) (negative : Bool) : BaseIO Address := do
  let count ← rowLength x
  let row ← magnitude x firstPlace
  let big ← newBig count
  copy (limbsOf big) row (limbRow count)
  intOf big negative

@[export lean_int_neg]
def intNegate (x : Address) : BaseIO Address := do
  if isSmall x then intOfWord (negated (halfSigned x)) else withSign x (!(← isNegative x))

@[export lean_nat_abs]
def intMagnitude (x : Address) : BaseIO Address := do
  if isSmall x then
    let value := halfSigned x
    return small (if isNegativeWord value then negated value else value)
  let count ← limbCount x
  let big ← newBig count
  copy (limbsOf big) (← magnitude x firstPlace) (limbRow count)
  natOf big

@[export lean_int_neg_succ_of_nat]
def intOfPredecessor (n : Address) : BaseIO Address := do
  let next ← natAdd n (small 1)
  dropValue n
  let positive ← intOfNat next
  let result ← intNegate positive
  dropValue positive
  return result

/-- The sum, the second number's sign changed if `flips`. -/
def bigIntAdd (a b : Address) (flips : Bool) : BaseIO Address := do
  let (n, m) := (← rowLength a, ← rowLength b)
  let (first, second) := (← magnitude a firstPlace, ← magnitude b secondPlace)
  let (negative, other) := (← isNegative a, (← isNegative b) != flips)
  if negative == other then
    intOf (← if n < m then addLimbs second m first n else addLimbs first n second m) negative
  else if (← compareLimbs first n second m) == 0 then intOf (← subtractLimbs second m first n) other
  else intOf (← subtractLimbs first n second m) negative

@[export lean_int_add]
def intAdd (a b : Address) : BaseIO Address := do
  if bothSmall a b then intOfWord (halfSigned a + halfSigned b) else bigIntAdd a b false

@[export lean_int_sub]
def intSubtract (a b : Address) : BaseIO Address := do
  if bothSmall a b then intOfWord (halfSigned a - halfSigned b) else bigIntAdd a b true

@[export lean_int_mul]
def intMultiply (a b : Address) : BaseIO Address := do
  if by_width false (bothSmall a b) then return ← intOfWord (halfSigned a * halfSigned b)
  let negative := (← isNegative a) != (← isNegative b)
  intOf (← multiplyLimbs (← magnitude a firstPlace) (← rowLength a) (← magnitude b secondPlace) (← rowLength b)) negative

/-- The quotient, rounded towards zero, or the remainder, which has the sign of `a`. -/
def intDivision (a b : Address) (wantsRemainder : Bool) : BaseIO Address := do
  let (n, m) := (← rowLength a, ← rowLength b)
  let (first, second) := (← magnitude a firstPlace, ← magnitude b secondPlace)
  if m == 0 || (← compareLimbs first n second m) == 0 then
    if !wantsRemainder then return nothing
    keepValue a
    return a
  let (negative, other) := (← isNegative a, ← isNegative b)
  intOf (← divideLimbs first n second m wantsRemainder) (if wantsRemainder then negative else negative != other)

@[export lean_int_div]
def intDivide (a b : Address) : BaseIO Address := do
  if bothSmall a b && b != nothing then intOfWord (quotientSigned (halfSigned a) (halfSigned b))
  else intDivision a b false

@[export lean_int_div_exact] def intDivideExact (a b : Address) : BaseIO Address := intDivide a b

@[export lean_int_mod]
def intRemainder (a b : Address) : BaseIO Address := do
  if bothSmall a b && b != nothing then return smallInt (remainderSigned (halfSigned a) (halfSigned b))
  else intDivision a b true

/-- The remainder that is never negative. -/
@[export lean_int_emod]
def intModulo (a b : Address) : BaseIO Address := do
  let rest ← intRemainder a b
  if b == nothing || !(← isNegative rest) then return rest
  let result ← bigIntAdd rest b (← isNegative b)
  dropValue rest
  return result

/-- The quotient that belongs to it. -/
@[export lean_int_ediv]
def intDivideDown (a b : Address) : BaseIO Address := do
  let quotient ← intDivide a b
  if b == nothing || !(← isNegative a) then return quotient
  let rest ← intRemainder a b
  let exact := rest == nothing
  dropValue rest
  if exact then return quotient
  let result ← bigIntAdd quotient (small 1) (!(← isNegative b))
  dropValue quotient
  return result

/-- 0, 1 or 2: less, equal or greater. -/
def intCompare (a b : Address) : BaseIO Address := do
  let (negative, other) := (← isNegative a, ← isNegative b)
  if negative != other then return if negative then 0 else 2
  let order ← compareLimbs (← magnitude a firstPlace) (← rowLength a) (← magnitude b secondPlace) (← rowLength b)
  return if negative then 2 - order else order

@[inline] def lessSmall (a b : Address) : Bool := by_width (lessSigned a b) (lessSigned (halfSigned a) (halfSigned b))

@[export lean_int_dec_eq]
def intEqual (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return a == b
  return (← intCompare a b) == 1
@[export lean_int_dec_lt]
def intLess (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return lessSmall a b
  return (← intCompare a b) == 0
@[export lean_int_dec_le]
def intAtMost (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return !lessSmall b a
  return (← intCompare a b) != 2
@[export lean_int_dec_nonneg] def intIsNatural (a : Address) : BaseIO Bool := return !(← isNegative a)

/-! ## Numbers of a fixed size with a sign: larger ones lose their upper bits -/

def intWord (a : Address) : BaseIO UInt32 := do
  if isSmall a then return (halfSigned a).toUInt32
  let value ← load32 (← magnitude a firstPlace)
  return if ← isNegative a then 0 - value else value

def intLong (a : Address) : BaseIO UInt64 := do
  let row ← magnitude a firstPlace
  let value ← if (← rowLength a) <= 1 then pure (← load32 row).toUInt64 else load64 row
  return if ← isNegative a then 0 - value else value

/-- The number with the sign that the bit `half` says. -/
@[inline] def spreadSign (value half : Address) : Address := (value ^^^ half) - half

@[export lean_int8_of_int] def int8OfInt (a : Address) : BaseIO UInt8 := return (← intWord a).toUInt8
@[export lean_int16_of_int] def int16OfInt (a : Address) : BaseIO UInt16 := return (← intWord a).toUInt16
@[export lean_int32_of_int] def int32OfInt (a : Address) : BaseIO UInt32 := intWord a
@[export lean_isize_of_int] def isizeOfInt (a : Address) : BaseIO USize := return (← intLong a).toUSize
@[export lean_int64_of_int] def int64OfInt (a : Address) : BaseIO UInt64 := intLong a

@[export lean_int8_of_nat] def int8OfNat (a : Address) : BaseIO UInt8 := uint8OfNat a
@[export lean_int16_of_nat] def int16OfNat (a : Address) : BaseIO UInt16 := uint16OfNat a
@[export lean_int32_of_nat] def int32OfNat (a : Address) : BaseIO UInt32 := uint32OfNat a
@[export lean_isize_of_nat] def isizeOfNat (a : Address) : BaseIO USize := usizeOfNat a
@[export lean_int64_of_nat] def int64OfNat (a : Address) : BaseIO UInt64 := uint64OfNat a

@[export lean_int8_to_int] def int8ToInt (a : UInt8) : Address := smallInt (spreadSign a.toAddress 0x80)
@[export lean_int16_to_int] def int16ToInt (a : UInt16) : Address := smallInt (spreadSign a.toAddress 0x8000)
@[export lean_int32_to_int] def int32ToInt (a : UInt32) : BaseIO Address :=
  intOfWord (by_width a (spreadSign a.toAddress 0x80000000))
@[export lean_isize_to_int] def isizeToInt (a : USize) : BaseIO Address := intOfLong a.toUInt64
@[export lean_int64_to_int_sint] def int64ToInt (a : UInt64) : BaseIO Address := intOfLong a

end Runtime
