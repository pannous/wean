import wean.Runtime.Int

/-! Floating-point numbers as text and in parts. -/

namespace Runtime
open Backend.Layout

/-- How a floating-point type lays out its bits. -/
structure FloatForm where
  fractionBits : Nat
  exponentBits : Nat

def longForm : FloatForm := ⟨52, 11⟩
def shortForm : FloatForm := ⟨23, 8⟩

/-- A number as `sign * fraction * 2 ^ exponent`. -/
structure FloatParts where
  negative : Bool
  fraction : Nat
  exponent : Int
  isInfinite : Bool
  isNumber : Bool

def FloatForm.parts (form : FloatForm) (bits : Nat) : FloatParts :=
  let fraction := bits % 2 ^ form.fractionBits
  let rest := bits / 2 ^ form.fractionBits
  let most := 2 ^ form.exponentBits - 1
  let exponent := rest % (most + 1)
  let least : Int := 1 - (most / 2 : Nat) - form.fractionBits
  { negative := rest > most
    fraction := if exponent == 0 then fraction else fraction + 2 ^ form.fractionBits
    exponent := if exponent == 0 then least else least + exponent - 1
    isInfinite := exponent == most && fraction == 0
    isNumber := exponent != most || fraction == 0 }

/-- The digits behind the point that C's `%f` writes. -/
def decimals : Nat := 6

/-- The nearest quotient, the even one of two. -/
def nearest (value divisor : Nat) : Nat :=
  let (quotient, twice) := (value / divisor, 2 * (value % divisor))
  if twice > divisor || (twice == divisor && quotient % 2 == 1) then quotient + 1 else quotient

def FloatParts.text (parts : FloatParts) : String :=
  let sign := if parts.negative then "-" else ""
  if !parts.isNumber then "NaN" else
  if parts.isInfinite then sign ++ "inf" else
  let unit := 10 ^ decimals
  let scaled := match parts.exponent with
    | .ofNat up => parts.fraction * unit * 2 ^ up
    | .negSucc down => nearest (parts.fraction * unit) (2 ^ (down + 1))
  -- a one before the digits keeps their zeros
  sign ++ toString (scaled / unit) ++ "." ++ ((toString (scaled % unit + unit)).drop 1).toString

@[export lean_float_to_string] def floatText (value : Float) : String := (longForm.parts value.toBits.toNat).text
@[export lean_float32_to_string] def float32Text (value : Float32) : String := (shortForm.parts value.toBits.toNat).text

def powerOfTwo (power : Int) : Float := .ofBits ((power + 1023).toNat.toUInt64 <<< 52)

/-- `value * 2 ^ power`, in steps that a number can hold. A step down leaves 53 bits above the least exponent, so that
only the last one rounds. -/
partial def scale (value : Float) (power : Int) : Float :=
  if power > 1023 then scale (value * powerOfTwo 1023) (power - 1023)
  else if power < -1022 then scale (value * powerOfTwo (-969)) (power + 969)
  else value * powerOfTwo power

/-- Beyond this power every number becomes zero or infinite. -/
def mostPower : Int := 2200

@[export lean_float_scaleb]
def floatScale (value : Float) (power : Address) : BaseIO Float := do
  if isSmall power then return scale value (max (-mostPower) (min mostPower (halfSigned power).toUInt32.toInt32.toInt))
  if value == 0 || (← isNegative power) then return 0
  return value * (1 / 0)

@[export lean_float32_scaleb]
def float32Scale (value : Float32) (power : Address) : BaseIO Float32 := return (← floatScale value.toFloat power).toFloat32

/-- The fraction from a half on and below one, and its exponent. -/
def split (value : Float) : Float × Int :=
  if value == 0 || !value.isFinite then (value, 0) else
  let bits := value.toBits
  let exponent := (bits >>> 52 &&& 0x7ff).toNat
  if exponent == 0 then
    let (fraction, power) := normal (value * powerOfTwo 54)
    (fraction, power - 54)
  else normal value
where
  normal (value : Float) : Float × Int :=
    let bits := value.toBits
    (.ofBits (bits &&& 0x800fffffffffffff ||| 0x3fe0000000000000), ((bits >>> 52 &&& 0x7ff).toNat : Int) - 1022)

@[export lean_float_frexp] def floatSplit (value : Float) : Float × Int := split value
@[export lean_float32_frexp]
def float32Split (value : Float32) : Float32 × Int :=
  let (fraction, power) := split value.toFloat
  (fraction.toFloat32, power)

/-- The nearest whole number, away from zero in the middle. -/
@[export round]
def floatRound (value : Float) : Float :=
  let size := value.abs
  if size < 4503599627370496 then
    let whole := size.floor
    let whole := if size - whole >= 0.5 then whole + 1 else whole
    -- the sign of zero stays
    .ofBits (whole.toBits ||| (value.toBits &&& 0x8000000000000000))
  else value
@[export roundf] def float32Round (value : Float32) : Float32 := (floatRound value.toFloat).toFloat32

end Runtime
