import wean.Runtime.Float

/-!
The functions of C's `math.h`. A number is taken as the exact fraction it is; the value is computed as an integer that
counts steps of `2 ^ -places`, exact to about a hundred bits beyond what a number holds, and is rounded once at the end.
-/

namespace Runtime.Math

/-- The binary places a computation keeps. -/
def places : Nat := 192

/-- A real number: how many steps of `2 ^ -places` it has. -/
abbrev Fixed := Int

def one : Fixed := 2 ^ places
@[inline] def times (a b : Fixed) : Fixed := (a * b) >>> places
@[inline] def over (a b : Fixed) : Fixed := (a <<< places) / b
def rootOf (a : Fixed) : Fixed := rootFrom (a.toNat <<< places) (2 ^ ((a.toNat <<< places).log2 / 2 + 1))
where
  /-- Newton's way from above, until it goes down no more. -/
  rootFrom (a : Nat) (guess : Nat) : Nat := Id.run do
    let mut guess := guess
    repeat
      let next := (guess + a / guess) / 2
      if next >= guess then break
      guess := next
    return guess

/-! ## From and to floating-point numbers -/

/-- `value * 2 ^ power` as the bits of the nearest number. -/
def _root_.Runtime.FloatForm.round (form : FloatForm) (value : Int) (power : Int) : Nat :=
  let size := value.natAbs
  let sign := if value < 0 then 2 ^ (form.fractionBits + form.exponentBits) else 0
  if size == 0 then sign else
  let half := 2 ^ (form.exponentBits - 1) - 1
  let least : Int := 1 - (half : Int) - form.fractionBits
  -- the last bit's power: the number's own, but no less than the least there is
  let last := max least ((size.log2 : Int) + power - form.fractionBits)
  let down := last - power
  let fraction := if down <= 0 then size <<< (-down).toNat else nearest size (2 ^ down.toNat)
  -- an overflow of the fraction goes on into the exponent
  let bits := (last - least).toNat * 2 ^ form.fractionBits + fraction
  sign + min bits ((2 ^ form.exponentBits - 1) * 2 ^ form.fractionBits)

/-- A number that is finite, as steps. Its places below the last step are lost. -/
def ofParts (parts : FloatParts) : Fixed :=
  let size : Int := (parts.fraction : Int)
  let power := parts.exponent + places
  let size := if power < 0 then size >>> (-power).toNat else size <<< power.toNat
  if parts.negative then -size else size

/-! ## Constants -/

/-- The sum of `first / divisor k` with `first` divided by `step` each time, the signs in turn if `alternates`. -/
def inverseSeries (step : Nat) (scale : Nat) (alternates : Bool) : Nat := Id.run do
  let mut term := scale / step
  let mut sum : Int := term
  let mut k := 1
  while term != 0 do
    term := term / (step * step)
    let part : Int := term / (2 * k + 1)
    sum := if alternates && k % 2 == 1 then sum - part else sum + part
    k := k + 1
  return sum.toNat

/-- Places of `pi` for the largest numbers, whose whole turns are taken away. -/
def longPlaces : Nat := 1024 + places + 64

/-- Machin's formula. -/
def longPi : Nat :=
  let scale := 2 ^ longPlaces
  4 * (4 * inverseSeries 5 scale true - inverseSeries 239 scale true)
def halfPi : Fixed := (longPi >>> (longPlaces - places + 1) : Nat)
def pi : Fixed := (longPi >>> (longPlaces - places) : Nat)

/-- The logarithm of two: `2 * artanh (1/3)`. -/
def logTwo : Fixed := (2 * inverseSeries 3 (2 ^ (places + 32)) false >>> 32 : Nat)

/-! ## Series -/

/-- The sum of a term and those after it; `next k` makes the next one. -/
@[specialize] def sumFrom (first : Fixed) (next : Nat → Fixed → Fixed) : Fixed := Id.run do
  let mut term := first
  let mut sum := first
  let mut k := 1
  while term.natAbs > 1 do
    term := next k term
    sum := sum + term
    k := k + 1
  return sum

def halvings : Nat := 12

/-- The exponential function as `fraction * 2 ^ power`. -/
def exponential (x : Fixed) : Fixed × Int :=
  let power := (x + logTwo / 2) / logTwo
  let rest := (x - power * logTwo) >>> halvings
  let sum := sumFrom one fun k term => times term rest / k
  (Nat.repeat (fun value => times value value) halvings sum, power)

/-- `artanh`, or `arctan` with signs in turn, near zero. -/
def inverseTangent (x : Fixed) (alternates : Bool) : Fixed :=
  let square := if alternates then -times x x else times x x
  Id.run do
    let mut term := x
    let mut sum := x
    let mut k := 1
    while term.natAbs > 1 do
      term := times term square
      sum := sum + term / (2 * k + 1 : Int)
      k := k + 1
    return sum

/-- The logarithm of a fraction of two positive numbers. -/
def logOf (value divisor : Nat) : Fixed :=
  -- brought between about 2/3 and 4/3 by a power of two
  let power : Int := (3 * value).log2 - (2 * divisor).log2
  let (value, divisor) := if power < 0 then (value <<< (-power).toNat, divisor) else (value, divisor <<< power.toNat)
  let ratio := over ((value : Int) - divisor) ((value : Int) + divisor)
  2 * inverseTangent ratio false + power * logTwo

/-- The angle of a point with positive or zero coordinates, not both zero. -/
def angleOf (y x : Nat) : Fixed :=
  if y > x then halfPi - upTo x y else upTo y x
where
  upTo (y x : Nat) : Fixed :=
    let steps := 4
    let halved := Nat.repeat (fun t => over t (one + rootOf (one + times t t))) steps (over y x)
    inverseTangent halved true <<< steps

/-- Sine and cosine of a number below one. -/
def turn (x : Fixed) : Fixed × Fixed :=
  let square := -times x x
  (sumFrom x fun k term => times term square / ((2 * k) * (2 * k + 1) : Nat),
   sumFrom one fun k term => times term square / ((2 * k - 1) * (2 * k) : Nat))

/-- Sine and cosine of any number. -/
def sineAndCosine (parts : FloatParts) : Fixed × Fixed :=
  let up := parts.exponent + longPlaces
  let size := if up < 0 then parts.fraction >>> (-up).toNat else parts.fraction <<< up.toNat
  let quarter := longPi / 2
  let quarters := (size + quarter / 2) / quarter
  let rest : Fixed := ((size : Int) - (quarters * quarter : Nat)) >>> (longPlaces - places)
  let (sine, cosine) := turn rest
  let (sine, cosine) := match quarters % 4 with
    | 0 => (sine, cosine)
    | 1 => (cosine, -sine)
    | 2 => (-sine, -cosine)
    | _ => (-cosine, sine)
  (if parts.negative then -sine else sine, cosine)

/-! ## The functions

Each is given for one form of numbers by its bits. What C says of zero, the infinite and what is no number comes
first. -/

section
variable (form : FloatForm)

/-- A real result as bits. -/
@[inline] def real (value : Fixed) (power : Int := 0) : Nat := form.round value (power - places)
def signBit : Nat := 2 ^ (form.fractionBits + form.exponentBits)
def infinite (negative : Bool := false) : Nat :=
  (if negative then signBit form else 0) + (2 ^ form.exponentBits - 1) * 2 ^ form.fractionBits
def noNumber : Nat := infinite form + 2 ^ (form.fractionBits - 1)
def zero (negative : Bool := false) : Nat := if negative then signBit form else 0

end

/-- Below `2 ^ -30` a function that begins with `x` gives `x` itself. -/
def isTiny (parts : FloatParts) : Bool := parts.fraction == 0 || (parts.fraction.log2 : Int) + parts.exponent < -30

/-- Whether a number is `2 ^ 12` or more: far beyond where the exponential function ends. -/
def isVast (parts : FloatParts) : Bool := parts.fraction != 0 && (parts.fraction.log2 : Int) + parts.exponent >= 12

/-- A number as a fraction of two whole ones, without its sign. -/
def fractionOf (parts : FloatParts) : Nat × Nat :=
  if parts.exponent < 0 then (parts.fraction, 2 ^ (-parts.exponent).toNat) else (parts.fraction <<< parts.exponent.toNat, 1)

/-- A function of one number: its bits and its parts. -/
abbrev Function := FloatForm → Nat → FloatParts → Nat

@[inline] def signed (negative : Bool) (value : Fixed) : Fixed := if negative then -value else value

/-- `exp (x * factor)` -/
def expWith (factor : Fixed) : Function := fun form _ x =>
  if x.isInfinite || isVast x then if x.negative then zero form else infinite form
  else
    let (value, power) := exponential (times (ofParts x) factor)
    real form value power

/-- `log x / divisor` -/
def logWith (divisor : Fixed) : Function := fun form _ x =>
  if x.fraction == 0 && !x.isInfinite then infinite form true
  else if x.negative then noNumber form
  else if x.isInfinite then infinite form
  else
    let (value, below) := fractionOf x
    real form (over (logOf value below) divisor)

def sin : Function := fun form bits x =>
  if x.isInfinite then noNumber form else if isTiny x then bits else real form (sineAndCosine x).1
def cos : Function := fun form _ x => if x.isInfinite then noNumber form else real form (sineAndCosine x).2
def tan : Function := fun form bits x =>
  if x.isInfinite then noNumber form else if isTiny x then bits else
  let (sine, cosine) := sineAndCosine x
  real form (over sine cosine)

def atan : Function := fun form bits x =>
  if x.isInfinite then real form (signed x.negative halfPi) else if isTiny x then bits else
  let (value, below) := fractionOf x
  real form (signed x.negative (angleOf value below))

/-- The other side of a right triangle whose longest one is `below`. -/
def otherSide (value below : Nat) : Fixed := rootOf (one - times (over value below) (over value below))

def asin : Function := fun form bits x =>
  let (value, below) := fractionOf x
  if x.isInfinite || value > below then noNumber form else if isTiny x then bits else
  real form (signed x.negative (angleOf (over value below).toNat (otherSide value below).toNat))
def acos : Function := fun form _ x =>
  let (value, below) := fractionOf x
  if x.isInfinite || value > below then noNumber form else
  let angle := angleOf (otherSide value below).toNat (over value below).toNat
  real form (if x.negative then pi - angle else angle)

/-- `exp x` and `exp (-x)` for the size of a number that is not vast. -/
def bothExponentials (x : FloatParts) : Fixed × Fixed :=
  let (value, power) := exponential (ofParts x)
  let (inverse, power') := exponential (-ofParts x)
  let shift (value : Fixed) (power : Int) := if power < 0 then value >>> (-power).toNat else value <<< power.toNat
  (shift value power, shift inverse power')

def sinh : Function := fun form bits x =>
  if x.isInfinite || isVast x then infinite form x.negative else if isTiny x then bits else
  let (up, down) := bothExponentials x
  real form (up - down) (-1)
def cosh : Function := fun form _ x =>
  if x.isInfinite || isVast x then infinite form else
  let (up, down) := bothExponentials x
  real form (up + down) (-1)
def tanh : Function := fun form bits x =>
  if x.isInfinite || isVast x then real form (signed x.negative one) else if isTiny x then bits else
  let (up, down) := bothExponentials x
  real form (over (up - down) (up + down))

def asinh : Function := fun form bits x =>
  if x.isInfinite || isTiny x then bits else
  let size := (ofParts { x with negative := false })
  real form (signed x.negative (logOf (size + rootOf (one + times size size)).toNat one.toNat))
def acosh : Function := fun form _ x =>
  let size := ofParts x
  if x.negative || size < one && !x.isInfinite then noNumber form else if x.isInfinite then infinite form else
  real form (logOf (size + rootOf (times size size - one)).toNat one.toNat)
def atanh : Function := fun form bits x =>
  let (value, below) := fractionOf x
  if x.isInfinite || value > below then noNumber form
  else if value == below then infinite form x.negative
  else if isTiny x then bits
  else real form (signed x.negative (logOf (below + value) (below - value))) (-1)

def cbrt : Function := fun form bits x =>
  if x.isInfinite || x.fraction == 0 then bits else
  let (value, below) := fractionOf x
  let (root, power) := exponential (logOf value below / 3)
  real form (signed x.negative root) power

def atan2 (form : FloatForm) (y x : FloatParts) : Nat :=
  let angle : Fixed :=
    if y.isInfinite && x.isInfinite then halfPi / 2
    else if y.isInfinite then halfPi
    else if x.isInfinite || y.fraction == 0 then 0
    else
      let ((a, b), (c, d)) := (fractionOf y, fractionOf x)
      angleOf (a * d) (b * c)
  let isSmall := !x.negative && !y.isInfinite && !x.isInfinite && y.fraction != 0 && angle < one >>> 30
  if isSmall then
    -- the quotient itself, however small it is
    let ((a, b), (c, d)) := (fractionOf y, fractionOf x)
    let (value, below) := (a * d, b * c)
    let up := below.log2 + places - value.log2
    form.round (signed y.negative ((value <<< up) / below : Nat)) (-(up : Int))
  else
    let angle := if x.negative then pi - angle else angle
    if angle == 0 then zero form y.negative else real form (signed y.negative angle)

/-- Whether a number is whole, and then whether it is odd. -/
def wholeness (x : FloatParts) : Bool × Bool :=
  let (value, below) := fractionOf x
  (value % below == 0, value / below % 2 == 1)

/-- Whole powers up to here are computed as they are, for only they can lie in the middle of two numbers. -/
def mostExact : Nat := 64

def pow (form : FloatForm) (x y : FloatParts) : Nat :=
  let (whole, odd) := if y.isInfinite then (true, false) else wholeness y
  let negative := x.negative && whole && odd
  let (base, below) := fractionOf x
  let unit := !x.isInfinite && base == below
  let oneBits := form.round 1 0
  if y.fraction == 0 && !y.isInfinite || unit && !x.negative then oneBits
  else if !x.isNumber || !y.isNumber then noNumber form
  else if unit && y.isInfinite then oneBits
  else if y.isInfinite then if (x.isInfinite || base > below) != y.negative then infinite form else zero form
  else if x.isInfinite then if y.negative then zero form negative else infinite form negative
  else if base == 0 then if y.negative then infinite form negative else zero form negative
  else if x.negative && !whole then noNumber form
  else
    let (exponent, divisor) := fractionOf y
    if whole && !y.negative && exponent / divisor <= mostExact then
      let exponent := exponent / divisor
      form.round (signed negative (x.fraction ^ exponent : Nat)) (x.exponent * exponent)
    else
      let log := (logOf base below * exponent) / divisor
      let log := signed y.negative log
      if log.natAbs >= one.natAbs <<< 12 then if log < 0 then zero form negative else infinite form negative else
      let (value, power) := exponential log
      real form (signed negative value) power

/-! ## Under their names -/

@[inline] def long (function : Function) (x : Float) : Float :=
  let bits := x.toBits.toNat
  let parts := longForm.parts bits
  if parts.isNumber then .ofBits (function longForm bits parts).toUInt64 else x
@[inline] def short (function : Function) (x : Float32) : Float32 :=
  let bits := x.toBits.toNat
  let parts := shortForm.parts bits
  if parts.isNumber then .ofBits (function shortForm bits parts).toUInt32 else x

def exp : Function := expWith one
def exp2 : Function := expWith logTwo
def log : Function := logWith one
def log2 : Function := logWith logTwo
def log10 : Function := logWith (logOf 10 1)

set_option hygiene false in
macro "exported " names:ident* : command => do
  let made ← names.mapM fun name => do
    let text := name.getId.toString
    let (long', short') := (Lean.mkIdent (.mkSimple (text ++ "Long")), Lean.mkIdent (.mkSimple (text ++ "Short")))
    let symbol := Lean.mkIdent (.mkSimple (text ++ "f"))
    return #[← `(@[export $name] def $long' (x : Float) : Float := long $name x),
             ← `(@[export $symbol] def $short' (x : Float32) : Float32 := short $name x)]
  return ⟨Lean.mkNullNode made.flatten⟩

exported exp exp2 log log2 log10 sin cos tan asin acos atan sinh cosh tanh asinh acosh atanh cbrt

@[export atan2] def atan2Long (y x : Float) : Float :=
  if y.isNaN || x.isNaN then y + x else
  .ofBits (atan2 longForm (longForm.parts y.toBits.toNat) (longForm.parts x.toBits.toNat)).toUInt64
@[export atan2f] def atan2Short (y x : Float32) : Float32 :=
  if y.isNaN || x.isNaN then y + x else
  .ofBits (atan2 shortForm (shortForm.parts y.toBits.toNat) (shortForm.parts x.toBits.toNat)).toUInt32
@[export pow] def powLong (x y : Float) : Float :=
  .ofBits (pow longForm (longForm.parts x.toBits.toNat) (longForm.parts y.toBits.toNat)).toUInt64
@[export powf] def powShort (x y : Float32) : Float32 :=
  .ofBits (pow shortForm (shortForm.parts x.toBits.toNat) (shortForm.parts y.toBits.toNat)).toUInt32

end Runtime.Math
