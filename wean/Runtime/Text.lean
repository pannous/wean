import wean.Runtime.Nat

/-!
Texts: UTF-8 with a zero behind the last byte, their length in characters beside. Positions are natural numbers that
count bytes; what is no valid one is answered as `lean/src/runtime/object.cpp` does.
-/

namespace Runtime
open Backend.Layout

@[inline] def textBytes (x : Address) : Address := x.past textBytesAt
/-- The bytes without the closing zero. -/
@[inline] def textSize (x : Address) : BaseIO Address := return (← load (x.past textSizeAt)) - 1
@[inline] def textLength (x : Address) : BaseIO Address := load (x.past textLengthAt)

/-- A text of `size` bytes that are still to be written, with room for more. -/
def newText (size length room : Address) : BaseIO Address := do
  let x ← allocate (← bytesFor (textBytesAt + 1) room 1) 0 Tag.string.code.toAddress
  store (x.past textSizeAt) (size + 1)
  store (x.past textCapacityAt) ((← roomOf x) - textBytesAt.toAddress)
  store (x.past textLengthAt) length
  store8 (textBytes x + size) 0
  return x

def emptyText : BaseIO Address := newText 0 0 0

/-- A text with other owners is copied, one without room moves to twice its size. Takes `x`. -/
def textWithRoom (x more : Address) : BaseIO Address := do
  let size ← textSize x
  if (← isExclusive x) && size + more < (← load (x.past textCapacityAt)) then return x
  let copied ← newText size (← textLength x) (withSpare (textBytesAt + 1) (size + more) size 1)
  copy (textBytes copied) (textBytes x) size
  drop x
  return copied

/-! ## Characters -/

@[inline] def isFirstByte (byte : Address) : Bool := byte &&& 0xc0 != 0x80 && byte < 0xf8

/-- How many bytes the character has that begins with this one. -/
def bytesFrom (first : Address) : Address :=
  if first < 0xc0 then 1 else if first < 0xe0 then 2 else if first < 0xf0 then 3 else if first < 0xf8 then 4 else 1

def bytesOf (char : Address) : Address :=
  if char < 0x80 then 1 else if char < 0x800 then 2 else if char < 0x10000 then 3 else 4

@[inline] def following (char shift : Address) : Address := 0x80 ||| char >>> shift &&& 0x3f

def writeChar (place char : Address) : BaseIO Unit := do
  if char < 0x80 then store8 place char
  else if char < 0x800 then
    store8 place (char >>> 6 ||| 0xc0)
    store8 (place + 1) (following char 0)
  else if char < 0x10000 then
    store8 place (char >>> 12 ||| 0xe0)
    store8 (place + 1) (following char 6)
    store8 (place + 2) (following char 0)
  else
    store8 place (char >>> 18 ||| 0xf0)
    store8 (place + 1) (following char 12)
    store8 (place + 2) (following char 6)
    store8 (place + 3) (following char 0)

/-- What `readChar` gives for bytes that are no character. -/
@[inline] def noChar : Address := 0xffffffff
/-- The character `A`, which stands for none. -/
@[inline] def defaultChar : UInt32 := 65

@[inline] def tail (place : Address) : BaseIO Address := return (← load8 place) &&& 0x3f

/-- The character at a place, of which `left` bytes are still the text's. -/
def readChar (place left : Address) : BaseIO Address := do
  let first ← load8 place
  if first < 0x80 then return first
  let count := bytesFrom first
  if count == 1 || count > left then return noChar
  let second ← tail (place + 1)
  if count == 2 then
    let char := (first &&& 0x1f) <<< 6 ||| second
    return if char < 0x80 then noChar else char
  let third ← tail (place + 2)
  if count == 3 then
    let char := (first &&& 0x0f) <<< 12 ||| second <<< 6 ||| third
    return if char < 0x800 || (char >= 0xd800 && char <= 0xdfff) then noChar else char
  let char := (first &&& 0x07) <<< 18 ||| second <<< 12 ||| third <<< 6 ||| (← tail (place + 3))
  return if char < 0x10000 || char > 0x10ffff then noChar else char

partial def countChars (place stop count : Address) : BaseIO Address := do
  if place == stop then return count
  countChars (place + 1) stop (if (← load8 place) &&& 0xc0 == 0x80 then count else count + 1)

/-- A text of bytes that are known to be characters. -/
def textOf (place size : Address) : BaseIO Address := do
  let x ← newText size (← countChars place (place + size) 0) size
  copy (textBytes x) place size
  return x

/-! ## What Lean's `String` calls -/

@[export lean_string_push]
def textPush (x : Address) (char : UInt32) : BaseIO Address := do
  let more := bytesOf char.toAddress
  let x ← textWithRoom x more
  let size ← textSize x
  writeChar (textBytes x + size) char.toAddress
  store (x.past textSizeAt) (size + more + 1)
  store (x.past textLengthAt) ((← textLength x) + 1)
  store8 (textBytes x + size + more) 0
  return x

/-- Appends `more` bytes that are `chars` characters. Takes `x`. -/
def appendRow (x bytes more chars : Address) : BaseIO Address := do
  let length := (← textLength x) + chars
  let x ← textWithRoom x more
  let size ← textSize x
  copy (textBytes x + size) bytes more
  store (x.past textSizeAt) (size + more + 1)
  store (x.past textLengthAt) length
  store8 (textBytes x + size + more) 0
  return x

@[export lean_string_append]
def textAppend (x other : Address) : BaseIO Address := do
  appendRow x (textBytes other) (← textSize other) (← textLength other)

@[export lean_string_length] def textLengthNat (x : Address) : BaseIO Address := return small (← textLength x)
@[export lean_string_utf8_byte_size] def textSizeNat (x : Address) : BaseIO Address := return small (← textSize x)

/-- The character at a position, or `noChar`. -/
def charAt (x position : Address) : BaseIO Address := do
  if !isSmall position then return noChar
  let at_ := smallValue position
  let size ← textSize x
  if at_ >= size then return noChar
  readChar (textBytes x + at_) (size - at_)

@[export lean_string_utf8_get]
def textGet (x position : Address) : BaseIO UInt32 := do
  let char ← charAt x position
  return if char == noChar then defaultChar else char.toUInt32

@[export lean_string_utf8_get_fast] def textGetFast (x position : Address) : BaseIO UInt32 := textGet x position

@[export lean_string_utf8_get_opt]
def textGetOption (x position : Address) : BaseIO Address := do
  let char ← charAt x position
  if char == noChar then return nothing
  newWith 1 (← boxWord char.toUInt32)

@[export lean_string_utf8_next]
def textNext (x position : Address) : BaseIO Address := do
  if !isSmall position then return ← natAdd position (small 1)
  let at_ := smallValue position
  if at_ >= (← textSize x) then return ← natOfWord (at_ + 1)
  return small (at_ + bytesFrom (← load8 (textBytes x + at_)))

@[export lean_string_utf8_next_fast] def textNextFast (x position : Address) : BaseIO Address := textNext x position

partial def firstByteBefore (bytes at_ : Address) : BaseIO Address := do
  if at_ == 0 || isFirstByte (← load8 (bytes + at_)) then return at_
  firstByteBefore bytes (at_ - 1)

@[export lean_string_utf8_prev]
def textPrevious (x position : Address) : BaseIO Address := do
  if !isSmall position then return ← natSubtract position (small 1)
  let at_ := smallValue position
  if at_ == 0 then return nothing
  if at_ > (← textSize x) then return small (at_ - 1)
  return small (← firstByteBefore (textBytes x) (at_ - 1))

@[export lean_string_utf8_at_end]
def textAtEnd (x position : Address) : BaseIO Bool := do
  return !isSmall position || smallValue position >= (← textSize x)

@[export lean_string_is_valid_pos]
def textIsValid (x position : Address) : BaseIO Bool := do
  if !isSmall position then return false
  let at_ := smallValue position
  let size ← textSize x
  if at_ >= size then return at_ == size
  return isFirstByte (← load8 (textBytes x + at_))

/-- The part from one position to another; an end inside a character means the text's end. -/
@[export lean_string_utf8_extract]
def textExtract (x start stop : Address) : BaseIO Address := do
  let size ← textSize x
  let start := if isSmall start then smallValue start else size
  let stop := if isSmall stop then smallValue stop else size
  if start >= stop || start >= size then return ← emptyText
  let bytes := textBytes x
  if !isFirstByte (← load8 (bytes + start)) then return ← emptyText
  let stop ← if stop >= size then pure size else do
    pure (if isFirstByte (← load8 (bytes + stop)) then stop else size)
  textOf (bytes + start) (stop - start)

@[export lean_string_utf8_extract_fast]
def textExtractFast (x start stop : Address) : BaseIO Address := textExtract x start stop

@[export lean_string_utf8_set]
def textSet (x position : Address) (char : UInt32) : BaseIO Address := do
  if !isSmall position then return x
  let at_ := smallValue position
  let size ← textSize x
  if at_ >= size then return x
  let first ← load8 (textBytes x + at_)
  if !isFirstByte first then return x
  let (old, new) := (bytesFrom first, bytesOf char.toAddress)
  let x ← textWithRoom x new
  let place := textBytes x + at_
  copy (place + new) (place + old) (size - at_ - old + 1)
  writeChar place char.toAddress
  store (x.past textSizeAt) (size - old + new + 1)
  return x

@[export lean_string_get_byte_fast]
def textByte (x position : Address) : BaseIO UInt8 := return (← load8 (textBytes x + smallValue position)).toUInt8
@[export lean_string_uget_byte_fast]
def textByteAt (x : Address) (at_ : USize) : BaseIO UInt8 := return (← load8 (textBytes x + at_.toAddress)).toUInt8

/-! ## Comparing -/

/-- 0, 1 or 2: less, equal or greater, of rows of the same size. -/
partial def compareBytes (a b left : Address) : BaseIO Address := do
  if left == 0 then return 1
  -- a word only where there is one: behind the last bytes the memory may end
  if left >= word 1 then
    if (← load a) == (← load b) then return ← compareBytes (a + word 1) (b + word 1) (left - word 1)
  let (x, y) := (← load8 a, ← load8 b)
  if x == y then compareBytes (a + 1) (b + 1) (left - 1) else return if x < y then 0 else 2

/-- Compares rows, of which a shorter one is less if the longer begins with it. -/
def compareRows (a n b m : Address) : BaseIO Address := do
  let order ← compareBytes a b (if n < m then n else m)
  return if order != 1 then order else if n < m then 0 else if n == m then 1 else 2

def compareTexts (a b : Address) : BaseIO Address := do
  compareRows (textBytes a) (← textSize a) (textBytes b) (← textSize b)

@[export lean_string_dec_eq]
def textEqual (a b : Address) : BaseIO Bool := do
  if a == b then return true
  let size ← textSize a
  if size != (← textSize b) then return false
  return (← compareBytes (textBytes a) (textBytes b) size) == 1

@[export lean_string_dec_lt] def textLess (a b : Address) : BaseIO Bool := return (← compareTexts a b) == 0
@[export lean_string_compare] def textCompare (a b : Address) : BaseIO UInt8 := return (← compareTexts a b).toUInt8

@[export lean_string_memcmp]
def textPartsEqual (a b start start' size : Address) : BaseIO Bool := do
  return (← compareBytes (textBytes a + smallValue start) (textBytes b + smallValue start') (smallValue size)) == 1

/-! ## Lists of characters -/

partial def pushList (text list : Address) : BaseIO Address := do
  if isSmall list then return text
  pushList (← textPush text (← unboxWord (← fieldOf list 0))) (← fieldOf list 1)

@[export lean_string_mk]
def textOfList (list : Address) : BaseIO Address := do
  let text ← pushList (← emptyText) list
  dropValue list
  return text

/-- The characters before a place, before a list. -/
partial def listFrom (bytes at_ size list : Address) : BaseIO Address := do
  if at_ == 0 then return list
  let start ← firstByteBefore bytes (at_ - 1)
  listFrom bytes start size (← newPair 1 (← boxWord (← readChar (bytes + start) (size - start)).toUInt32) list)

@[export lean_string_data]
def listOfText (x : Address) : BaseIO Address := do
  let size ← textSize x
  let list ← listFrom (textBytes x) size size nothing
  drop x
  return list

/-! ## Numbers in decimal -/

partial def decimalFrom (place : Address) (value : UInt64) : BaseIO Address := do
  let place := place - 1
  store8 place (48 + (value % 10).toAddress)
  if value < 10 then return place else decimalFrom place (value / 10)

/-- The digits are written before a place that has room for all of a word's. -/
@[export lean_string_of_usize]
def textOfSize (value : USize) : BaseIO Address := do
  let digits := 20
  let x ← newText digits digits digits
  let stop := textBytes x + digits
  let start ← decimalFrom stop value.toUInt64
  let count := stop - start
  copy (textBytes x) start count
  store8 (textBytes x + count) 0
  store (x.past textSizeAt) (count + 1)
  store (x.past textLengthAt) count
  return x

/-! ## Hashing (MurmurHash64A, `lean/src/runtime/hash.cpp`) -/

@[inline] def hashFactor : UInt64 := 0xc6a4a7935bd1e995
@[inline] def hashShift : UInt64 := 47

partial def hashWords (place stop : Address) (hash : UInt64) : BaseIO UInt64 := do
  if place == stop then return hash
  let k := (← load64 place) * hashFactor
  let k := (k ^^^ k >>> hashShift) * hashFactor
  hashWords (place + 8) stop ((hash ^^^ k) * hashFactor)

/-- The last bytes, fewer than eight, as one number. -/
partial def lastBytes (place count : Address) (value : UInt64) : BaseIO UInt64 := do
  if count == 0 then return value
  lastBytes place (count - 1) (value <<< 8 ||| (← load8 (place + count - 1)).toUInt64)

def hashBytes (place size : Address) (seed : UInt64) : BaseIO UInt64 := do
  let whole := wholeLongs size
  let hash ← hashWords place (place + whole) (seed ^^^ size.toUInt64 * hashFactor)
  let hash ← if whole == size then pure hash else do
    pure ((hash ^^^ (← lastBytes (place + whole) (size - whole) 0)) * hashFactor)
  let hash := (hash ^^^ hash >>> hashShift) * hashFactor
  return hash ^^^ hash >>> hashShift

/-- What the hash of a text and of a row of bytes begins with. -/
@[inline] def textSeed : UInt64 := 11

@[export lean_string_hash]
def textHash (x : Address) : BaseIO UInt64 := do hashBytes (textBytes x) (← textSize x) textSeed

/-! ## Slices: a text or a row of bytes, where the part begins and where it ends -/

structure Row where
  place : Address
  size : Address

/-- The bytes of a slice; those of its whole begin at `bytes`. -/
@[inline] def rowOfSlice (slice : Address) (bytes : Address → Address) : BaseIO Row := do
  let start := smallValue (← fieldOf slice 1)
  return ⟨bytes (← fieldOf slice 0) + start, smallValue (← fieldOf slice 2) - start⟩

@[export lean_slice_hash]
def sliceHash (slice : Address) : BaseIO UInt64 := do
  let row ← rowOfSlice slice textBytes
  hashBytes row.place row.size textSeed

@[export lean_slice_dec_lt]
def sliceLess (a b : Address) : BaseIO Bool := do
  let (a, b) := (← rowOfSlice a textBytes, ← rowOfSlice b textBytes)
  return (← compareRows a.place a.size b.place b.size) == 0

@[export lean_uint64_mix_hash, inline]
def mixHash (hash other : UInt64) : UInt64 :=
  let k := other * hashFactor
  let k := (k ^^^ k >>> hashShift) ^^^ hashFactor
  (hash ^^^ k) * hashFactor

end Runtime
