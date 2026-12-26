import wean.Runtime.Limbs

/-! Natural numbers: small ones below `smallLimit`, larger ones as limbs. The arguments stay the caller's. -/

namespace Runtime
open Backend.Layout

/-- How many limbs an address has. -/
@[inline] def wordLimbs : Nat := byWidth 1 2

/-- The number of a trimmed object. -/
def natOf (big : Address) : BaseIO Address := do
  let row := limbsOf big
  let count ← trimmed row (← limbCount big)
  if count <= wordLimbs.toAddress then
    let value ← if count == 0 then pure 0 else load row
    if value < smallLimit.toAddress then
      release big
      return small value
  setLimbCount big count
  return big

@[noinline] def bigOfWord (value : Address) : BaseIO Address := do
  let big ← newBig wordLimbs.toAddress
  store (limbsOf big) value
  return big

@[inline] def natOfWord (value : Address) : BaseIO Address := do
  if value < smallLimit.toAddress then return small value else bigOfWord value

def anyOfLong (value : UInt64) : BaseIO Address := do
  if by_width (value <= low) true then natOfWord value.toAddress else
  let big ← newBig 2
  store64 (limbsOf big) value
  return big

@[inline] def natOfLong (value : UInt64) : BaseIO Address := do
  if value < smallLimit.toUInt64 then return small value.toAddress else anyOfLong value

/-! A small number is a row of the limbs of an address in one of these two places. -/
@[inline] def firstPlace : Address := sharedAt.toAddress
@[inline] def secondPlace : Address := firstPlace + word 1

@[inline] def rowOf (x place : Address) : BaseIO Address := do
  if isSmall x then
    store place (smallValue x)
    return place
  return limbsOf x

@[inline] def rowLength (x : Address) : BaseIO Address := do
  if isSmall x then return if x == nothing then 0 else by_width 1 (if smallValue x > low then 2 else 1)
  limbCount x

@[inline] def bothSmall (a b : Address) : Bool := a &&& b &&& 1 != 0

@[noinline] def natCompare (a b : Address) : BaseIO Address := do
  compareLimbs (← rowOf a firstPlace) (← rowLength a) (← rowOf b secondPlace) (← rowLength b)

@[inline, export lean_nat_dec_eq]
def natEqual (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return a == b
  return (← natCompare a b) == 1

@[inline, export lean_nat_dec_lt]
def natLess (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return a < b
  return (← natCompare a b) == 0

@[inline, export lean_nat_dec_le]
def natAtMost (a b : Address) : BaseIO Bool := do
  if bothSmall a b then return a <= b
  return (← natCompare a b) != 2

@[noinline] def bigAdd (a b : Address) : BaseIO Address := do
  let (n, m) := (← rowLength a, ← rowLength b)
  let (first, second) := (← rowOf a firstPlace, ← rowOf b secondPlace)
  if n < m then natOf (← addLimbs second m first n) else natOf (← addLimbs first n second m)

@[inline, export lean_nat_add]
def natAdd (a b : Address) : BaseIO Address :=
  if bothSmall a b then natOfWord (smallValue a + smallValue b) else bigAdd a b

@[noinline] def bigSubtract (a b : Address) : BaseIO Address := do
  if (← natCompare a b) != 2 then return nothing
  natOf (← subtractLimbs (← rowOf a firstPlace) (← rowLength a) (← rowOf b secondPlace) (← rowLength b))

@[inline, export lean_nat_sub]
def natSubtract (a b : Address) : BaseIO Address := do
  if bothSmall a b then return if a < b then nothing else a - b ||| 1 else bigSubtract a b

@[inline, export lean_nat_pred]
def natPredecessor (a : Address) : BaseIO Address := natSubtract a (small 1)

/-- Whether the product of two numbers has at most 64 bits, as far as that is seen at once. -/
@[inline] def productIsShort (a b : Address) : BaseIO Bool :=
  return bothSmall a b && by_width true (leadingZeros (smallValue a) + leadingZeros (smallValue b) >= 64)

@[export lean_nat_mul]
def natMultiply (a b : Address) : BaseIO Address := do
  if (← productIsShort a b) then natOfLong ((smallValue a).toUInt64 * (smallValue b).toUInt64) else
  natOf (← multiplyLimbs (← rowOf a firstPlace) (← rowLength a) (← rowOf b secondPlace) (← rowLength b))

/-- Division by zero gives zero, and its remainder is the number itself. -/
def natDivision (a b : Address) (wantsRemainder : Bool) : BaseIO Address := do
  if b == nothing then
    if !wantsRemainder then return nothing
    keepValue a
    return a
  if (← natCompare a b) == 0 then
    if !wantsRemainder then return nothing
    keepValue a
    return a
  natOf (← divideLimbs (← rowOf a firstPlace) (← rowLength a) (← rowOf b secondPlace) (← rowLength b) wantsRemainder)

@[export lean_nat_div]
def natDivide (a b : Address) : BaseIO Address :=
  if bothSmall a b then return small (smallValue a / smallValue b) else natDivision a b false

@[export lean_nat_div_exact]
def natDivideExact (a b : Address) : BaseIO Address := natDivide a b

@[export lean_nat_mod]
def natRemainder (a b : Address) : BaseIO Address :=
  if bothSmall a b then return small (smallValue a % smallValue b) else natDivision a b true

partial def smallGcd (a b : Address) : Address := if b == 0 then a else smallGcd b (a % b)

@[export lean_nat_gcd]
partial def natGcd (a b : Address) : BaseIO Address := do
  if bothSmall a b then return small (smallGcd (smallValue a) (smallValue b))
  if b == nothing then
    keepValue a
    return a
  let rest ← natRemainder a b
  let result ← natGcd b rest
  dropValue rest
  return result

/-! ## Bits -/

inductive BitOperation where
  | and | or | xor

@[inline] def BitOperation.of (operation : BitOperation) (a b : UInt64) : UInt64 :=
  match operation with
  | .and => a &&& b
  | .or => a ||| b
  | .xor => a ^^^ b

partial def bitsFrom (operation : BitOperation) (a n b m to index : Address) : BaseIO Unit := do
  if index == 0 then return
  let index := index - 1
  setLimb to index (operation.of (← limbOrZero a n index) (← limbOrZero b m index))
  bitsFrom operation a n b m to index

def natBits (operation : BitOperation) (a b : Address) : BaseIO Address := do
  let (n, m) := (← rowLength a, ← rowLength b)
  let count := if n < m then m else n
  let result ← newBig count
  bitsFrom operation (← rowOf a firstPlace) n (← rowOf b secondPlace) m (limbsOf result) count
  natOf result

@[export lean_nat_land]
def natAnd (a b : Address) : BaseIO Address := if bothSmall a b then return a &&& b else natBits .and a b
@[export lean_nat_lor]
def natOr (a b : Address) : BaseIO Address := if bothSmall a b then return a ||| b else natBits .or a b
@[export lean_nat_lxor]
def natXor (a b : Address) : BaseIO Address := if bothSmall a b then return a ^^^ b ||| 1 else natBits .xor a b

/-- A shift by a number that is no small one would not fit into the memory. -/
@[export lean_nat_shiftl]
def natShiftUp (a by_ : Address) : BaseIO Address := do
  if a == nothing then return a
  if !isSmall by_ then trap else
  let by_ := smallValue by_
  let (limbs, bits) := (by_ >>> 5, by_ &&& 31)
  let count ← rowLength a
  let result ← newBig (limbs + count + 1)
  fill (limbsOf result) 0 (limbRow limbs)
  shiftUpFrom (← rowOf a firstPlace) count bits.toUInt64 (limbsOf result + limbRow limbs) 0 0
  natOf result

@[export lean_nat_shiftr]
def natShiftDown (a by_ : Address) : BaseIO Address := do
  if !isSmall by_ then return nothing
  let by_ := smallValue by_
  let (limbs, bits) := (by_ >>> 5, by_ &&& 31)
  if isSmall a then 
    return if by_width (limbs == 0) (by_ < 64) then small (smallValue a >>> by_width bits by_) else nothing
  let count ← rowLength a
  if limbs >= count then return nothing
  let result ← newBig (count - limbs)
  shiftDownFrom (limbsOf a + limbRow limbs) (count - limbs) bits.toUInt64 (limbsOf result) 0
  natOf result

@[export lean_nat_log2]
def natLog2 (a : Address) : BaseIO Address := do
  let count ← rowLength a
  if count == 0 then return nothing
  let top ← load32 ((← rowOf a firstPlace) + limbRow (count - 1))
  natOfWord (count * 32 - 1 - (leadingZeros32 top).toAddress)

/-- `result * base ^ exponent`; takes `base` and `result`. -/
partial def powerFrom (base exponent result : Address) : BaseIO Address := do
  if exponent == 0 then
    dropValue base
    return result
  let next ← if exponent &&& 1 == 0 then pure result else do
    let product ← natMultiply result base
    dropValue result
    pure product
  if exponent == 1 then
    dropValue base
    return next
  let square ← natMultiply base base
  dropValue base
  powerFrom square (exponent >>> 1) next

@[export lean_nat_pow]
def natPower (base exponent : Address) : BaseIO Address := do
  if exponent == nothing then return small 1
  if base <= small 1 then return base
  if !isSmall exponent then trap else
  keepValue base
  powerFrom base (smallValue exponent) (small 1)

/-! ## Numbers of a fixed size: larger ones lose their upper bits -/

@[inline] def lowWord (a : Address) : BaseIO UInt32 :=
  if isSmall a then return (smallValue a).toUInt32 else load32 (limbsOf a)
def lowLimbs (a : Address) : BaseIO UInt64 := do
  if (← limbCount a) == 1 then limb (limbsOf a) 0 else load64 (limbsOf a)
@[inline] def lowLong (a : Address) : BaseIO UInt64 := do
  if isSmall a then return (smallValue a).toUInt64 else lowLimbs a

@[export lean_uint8_of_nat] def uint8OfNat (a : Address) : BaseIO UInt8 := return (← lowWord a).toUInt8
@[export lean_uint8_of_nat_mk] def uint8OfNat' (a : Address) : BaseIO UInt8 := uint8OfNat a
@[export lean_uint16_of_nat] def uint16OfNat (a : Address) : BaseIO UInt16 := return (← lowWord a).toUInt16
@[export lean_uint16_of_nat_mk] def uint16OfNat' (a : Address) : BaseIO UInt16 := uint16OfNat a
@[inline, export lean_uint32_of_nat] def uint32OfNat (a : Address) : BaseIO UInt32 := lowWord a
@[export lean_uint32_of_nat_mk] def uint32OfNat' (a : Address) : BaseIO UInt32 := uint32OfNat a
@[inline, export lean_usize_of_nat] def usizeOfNat (a : Address) : BaseIO USize := return (← lowLong a).toUSize
@[export lean_usize_of_nat_mk] def usizeOfNat' (a : Address) : BaseIO USize := usizeOfNat a
@[inline, export lean_uint64_of_nat] def uint64OfNat (a : Address) : BaseIO UInt64 := lowLong a
@[export lean_uint64_of_nat_mk] def uint64OfNat' (a : Address) : BaseIO UInt64 := lowLong a

@[export lean_uint8_to_nat] def uint8ToNat (a : UInt8) : Address := small a.toAddress
@[export lean_uint16_to_nat] def uint16ToNat (a : UInt16) : Address := small a.toAddress
@[inline, export lean_uint32_to_nat] def uint32ToNat (a : UInt32) : BaseIO Address := natOfWord a.toAddress
@[inline, export lean_usize_to_nat] def usizeToNat (a : USize) : BaseIO Address := natOfLong a.toUInt64
@[inline, export lean_uint64_to_nat] def uint64ToNat (a : UInt64) : BaseIO Address := natOfLong a

end Runtime
