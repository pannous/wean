import wean.Runtime.Low

/-!
Arrays of values, of bytes and of floating-point numbers. All have their size, their room and then their values at the
same places; one with other owners is copied before it is changed.
-/

namespace Runtime
open Backend.Layout

@[inline] def arraySize (x : Address) : BaseIO Address := load (x.past arraySizeAt)
@[inline] def setArraySize (x size : Address) : BaseIO Unit := store (x.past arraySizeAt) size
@[inline] def arrayRoom (x : Address) : BaseIO Address := load (x.past arrayCapacityAt)
@[inline] def arrayValues (x : Address) : Address := x.past arrayValuesAt
@[inline] def arrayPlace (x index : Address) : Address := arrayValues x + word index

/-- Memory without fields. -/
@[inline] def newRoom (bytes : Address) : BaseIO Address := allocate bytes 0 Tag.scalarArray.code.toAddress

/-- An array whose values are still to be written; `width` is the bytes of one. -/
def newRow (tag : Tag) (width size room : Address) : BaseIO Address := do
  let x ← allocate (← bytesFor arrayValuesAt room width) width tag.code.toAddress
  setArraySize x size
  store (x.past arrayCapacityAt) (((← roomOf x) - arrayValuesAt.toAddress) / width)
  return x

@[inline] def newArray (size room : Address) : BaseIO Address := newRow .array wordBytes.toAddress size room

/-- What a new owner of all values of a copied row has to take: values have counts, numbers have none. -/
@[inline] def rowWithRoom (tag : Tag) (width : Address) (takeAll : Address → Address → BaseIO Unit) (x room : Address) :
    BaseIO Address := do
  let size ← arraySize x
  let alone ← isExclusive x
  if alone && room <= (← arrayRoom x) then return x
  let copied ← newRow tag width size (if room > (← arrayRoom x) then withSpare arrayValuesAt room size width else room)
  copy (arrayValues copied) (arrayValues x) (size * width)
  if alone then release x else
    takeAll (arrayValues copied) (arrayValues copied + size * width)
    drop x
  return copied

/-- The array itself or a copy of it that has one owner and room for `room` values. Takes `x`. -/
def arrayWithRoom (x room : Address) : BaseIO Address := rowWithRoom .array wordBytes.toAddress keepFrom x room
@[inline] def ownArray (x : Address) : BaseIO Address := do
  if ← isExclusive x then return x else arrayWithRoom x (← arraySize x)

/-! ## Arrays of values -/

def sizeOfNat (n : Address) : BaseIO Address := if isSmall n then return smallValue n else outOfMemory

@[export lean_mk_empty_array_with_capacity]
def emptyArray (room : Address) : BaseIO Address := do newArray 0 (← sizeOfNat room)

partial def fillFrom (place stop value : Address) : BaseIO Unit := do
  if place == stop then return
  store place value
  fillFrom (place.past wordBytes) stop value

@[export lean_mk_array]
def arrayOf (size value : Address) : BaseIO Address := do
  let size ← sizeOfNat size
  let x ← newArray size size
  if size == 0 then dropValue value else keepValueMany value (size - 1)
  fillFrom (arrayValues x) (arrayPlace x size) value
  return x

@[inline, export lean_array_get_size] def arraySizeNat (x : Address) : BaseIO Address := return small (← arraySize x)
@[inline, export lean_array_size] def arraySizeWord (x : Address) : BaseIO USize := return (← arraySize x).toUSize

/-- A value for another owner. -/
@[inline] def loadKept (place : Address) : BaseIO Address := do
  let value ← load place
  keepValue value
  return value

@[inline] def arrayLent (x index : Address) : BaseIO Address := load (arrayPlace x index)
@[inline] def arrayGet (x index : Address) : BaseIO Address := loadKept (arrayPlace x index)
@[inline, export lean_array_uget_borrowed] def arrayLentWide (x : Address) (index : USize) : BaseIO Address := arrayLent x index.toAddress
@[inline, export lean_array_uget] def arrayGetWide (x : Address) (index : USize) : BaseIO Address := arrayGet x index.toAddress
@[inline, export lean_array_fget_borrowed] def arrayLentNat (x index : Address) : BaseIO Address := arrayLent x (smallValue index)
@[inline, export lean_array_fget] def arrayGetNat (x index : Address) : BaseIO Address := arrayGet x (smallValue index)

@[inline] def isIndex (x index : Address) : BaseIO Bool := return isSmall index && smallValue index < (← arraySize x)


@[inline, export lean_array_get_borrowed]
def arrayLentOr (default x index : Address) : BaseIO Address := do
  if ← isIndex x index then return ← arrayLentNat x index
  panicked "Error: index out of bounds"
  return default

@[inline, export lean_array_get]
def arrayGetOr (default x index : Address) : BaseIO Address := do
  let value ← arrayLentOr default x index
  keepValue value
  return value

def arraySet (x index value : Address) : BaseIO Address := do
  let x ← ownArray x
  let place := arrayPlace x index
  let before ← load place
  store place value
  dropValue before
  return x

@[export lean_array_uset]
def arraySetWide (x : Address) (index : USize) (value : Address) : BaseIO Address := arraySet x index.toAddress value

@[export lean_array_fset]
def arraySetNat (x index value : Address) : BaseIO Address := arraySet x (smallValue index) value

@[export lean_array_set]
def arraySetOr (x index value : Address) : BaseIO Address := do
  if ← isIndex x index then return ← arraySetNat x index value
  panicked "Error: index out of bounds"
  dropValue value
  return x

@[export lean_array_push]
def arrayPush (x value : Address) : BaseIO Address := do
  let size ← arraySize x
  let x ← if (← isExclusive x) && size < (← arrayRoom x) then pure x else arrayWithRoom x (size + 1)
  store (arrayPlace x size) value
  setArraySize x (size + 1)
  return x

@[export lean_array_pop]
def arrayPop (x : Address) : BaseIO Address := do
  let x ← ownArray x
  let size ← arraySize x
  if size == 0 then return x
  setArraySize x (size - 1)
  dropValue (← load (arrayPlace x (size - 1)))
  return x

@[export lean_array_fswap]
def arraySwapNat (x i j : Address) : BaseIO Address := do
  let x ← ownArray x
  let (first, second) := (arrayPlace x (smallValue i), arrayPlace x (smallValue j))
  let value ← load first
  store first (← load second)
  store second value
  return x

@[export lean_array_swap]
def arraySwap (x i j : Address) : BaseIO Address := do
  if (← isIndex x i) && (← isIndex x j) then arraySwapNat x i j else return x

/-! ### Lists -/

partial def listLength (list count : Address) : BaseIO Address := do
  if isSmall list then return count
  listLength (← fieldOf list 1) (count + 1)

partial def copyList (list place : Address) : BaseIO Unit := do
  if isSmall list then return
  store place (← loadKept (list.past fieldsAt))
  copyList (← fieldOf list 1) (place.past wordBytes)

@[export lean_array_mk]
def arrayOfList (list : Address) : BaseIO Address := do
  let size ← listLength list 0
  let x ← newArray size size
  copyList list (arrayValues x)
  dropValue list
  return x

/-- The values from `start` to `place` before a list. -/
partial def listOfValues (start place list : Address) : BaseIO Address := do
  if place == start then return list
  let place := place - wordBytes.toAddress
  listOfValues start place (← newPair 1 (← loadKept place) list)

@[export lean_array_to_list]
def listOfArray (x : Address) : BaseIO Address := do
  let list ← listOfValues (arrayValues x) (arrayPlace x (← arraySize x)) nothing
  drop x
  return list

/-! ## Arrays of numbers -/

@[inline] def takesNothing (_ _ : Address) : BaseIO Unit := pure ()

@[export lean_sarray_size] def rowSizeWord (x : Address) : BaseIO USize := return (← arraySize x).toUSize

/-! ### Bytes -/

@[inline] def newBytes (size room : Address) : BaseIO Address := newRow .scalarArray 1 size room
def bytesWithRoom (x room : Address) : BaseIO Address := rowWithRoom .scalarArray 1 takesNothing x room
@[inline] def ownBytes (x : Address) : BaseIO Address := do bytesWithRoom x (← arraySize x)

def bytesOfRow (place size : Address) : BaseIO Address := do
  let x ← newBytes size size
  copy (arrayValues x) place size
  return x

@[export lean_mk_empty_byte_array] def emptyBytes (room : Address) : BaseIO Address := do newBytes 0 (← sizeOfNat room)
@[inline, export lean_byte_array_size] def bytesSizeNat (x : Address) : BaseIO Address := arraySizeNat x

partial def unboxBytes (place stop to : Address) : BaseIO Unit := do
  if place == stop then return
  store8 to (smallValue (← load place))
  unboxBytes (place.past wordBytes) stop (to + 1)

@[export lean_byte_array_mk]
def bytesOfArray (values : Address) : BaseIO Address := do
  let size ← arraySize values
  let x ← newBytes size size
  unboxBytes (arrayValues values) (arrayPlace values size) (arrayValues x)
  drop values
  return x

partial def boxBytes (place stop to : Address) : BaseIO Unit := do
  if place == stop then return
  store to (small (← load8 place))
  boxBytes (place + 1) stop (to.past wordBytes)

@[export lean_byte_array_data]
def arrayOfBytes (bytes : Address) : BaseIO Address := do
  let size ← arraySize bytes
  let x ← newArray size size
  boxBytes (arrayValues bytes) (arrayValues bytes + size) (arrayValues x)
  drop bytes
  return x

@[inline] def byteAt (x index : Address) : BaseIO UInt8 := return (← load8 (arrayValues x + index)).toUInt8
@[inline, export lean_byte_array_uget]
def byteAtWide (x : Address) (index : USize) : BaseIO UInt8 := byteAt x index.toAddress
@[inline, export lean_byte_array_fget]
def byteAtNat (x index : Address) : BaseIO UInt8 := byteAt x (smallValue index)
@[inline, export lean_byte_array_get]
def byteAtOr (x index : Address) : BaseIO UInt8 := do if ← isIndex x index then byteAtNat x index else return 0

def setByte (x index : Address) (value : UInt8) : BaseIO Address := do
  let x ← ownBytes x
  store8 (arrayValues x + index) value.toAddress
  return x
@[export lean_byte_array_uset]
def setByteWide (x : Address) (index : USize) (value : UInt8) : BaseIO Address := setByte x index.toAddress value
@[export lean_byte_array_fset]
def setByteNat (x index : Address) (value : UInt8) : BaseIO Address := setByte x (smallValue index) value
@[export lean_byte_array_set]
def setByteOr (x index : Address) (value : UInt8) : BaseIO Address := do
  if ← isIndex x index then setByteNat x index value else return x

@[export lean_byte_array_push]
def pushByte (x : Address) (value : UInt8) : BaseIO Address := do
  let size ← arraySize x
  let x ← bytesWithRoom x (size + 1)
  store8 (arrayValues x + size) value.toAddress
  setArraySize x (size + 1)
  return x

@[export lean_byte_array_hash]
def bytesHash (x : Address) : BaseIO UInt64 := do hashBytes (arrayValues x) (← arraySize x) textSeed

@[export lean_sarray_dec_eq]
def bytesEqual (a b : Address) : BaseIO Bool := do
  if a == b then return true
  let size ← arraySize a
  if size != (← arraySize b) then return false
  return (← compareBytes (arrayValues a) (arrayValues b) (size * (← otherOf a))) == 1

/-- A natural number for a place, what is too large as the largest one. Takes `n`. -/
def boundOfNat (n : Address) : BaseIO Address := do
  if isSmall n then return smallValue n
  drop n
  return refused

@[export lean_byte_array_copy_slice]
def copyBytes (source start target at_ count : Address) (exact : Bool) : BaseIO Address := do
  let (start, at_, count) := (← boundOfNat start, ← boundOfNat at_, ← boundOfNat count)
  let (sourceSize, size) := (← arraySize source, ← arraySize target)
  if start > sourceSize then return target
  let left := sourceSize - start
  let count := if count < left then count else left
  let at_ := if at_ < size then at_ else size
  let wanted := if at_ + count > size then at_ + count else size
  let _ := exact
  let target ← bytesWithRoom target wanted
  setArraySize target wanted
  copy (arrayValues target + at_) (arrayValues source + start) count
  return target

/-! ### Bytes and texts -/

@[export lean_string_to_utf8]
def bytesOfText (text : Address) : BaseIO Address := do bytesOfRow (textBytes text) (← textSize text)

@[export lean_string_from_utf8_unchecked]
def textOfBytes (bytes : Address) : BaseIO Address := do
  let text ← textOf (arrayValues bytes) (← arraySize bytes)
  drop bytes
  return text

/-- Whether a byte is a later one of a character. -/
@[inline] def isTail (byte : Address) : Bool := byte &&& 0xc0 == 0x80

/-- How many bytes the character at a place has, if there is one whose later bytes are marked as such; else zero. -/
partial def wholeChar (place stop : Address) : BaseIO Address := do
  let first ← load8 place
  let count := bytesFrom first
  if first >= 0x80 && (count == 1 || !(← areTails (place + 1) (place + count))) then return 0
  return if (← readChar place (stop - place)) == noChar then 0 else count
where
  areTails (place last : Address) : BaseIO Bool := do
    if place == last then return true
    if place >= stop then return false
    if !isTail (← load8 place) then return false
    areTails (place + 1) last

/-- Whether all that follows are characters. -/
partial def areChars (place stop : Address) : BaseIO Bool := do
  if place == stop then return true
  let count ← wholeChar place stop
  if count == 0 then return false
  areChars (place + count) stop

@[export lean_string_validate_utf8]
def bytesAreText (bytes : Address) : BaseIO Bool := do
  areChars (arrayValues bytes) (arrayValues bytes + (← arraySize bytes))

/-- What stands for bytes that are no character. -/
def replacementChar : UInt32 := 0xfffd

partial def nextFirstByte (place stop : Address) : BaseIO Address := do
  if place == stop then return place
  if !isTail (← load8 place) then return place
  nextFirstByte (place + 1) stop

/-- Appends what follows `start`, of which all before `place` are characters. Takes `text`. -/
partial def repairFrom (text start place stop : Address) : BaseIO Address := do
  let count ← if place == stop then pure 0 else wholeChar place stop
  if count != 0 then return ← repairFrom text start (place + count) stop
  let text ← appendRow text start (place - start) (← countChars start place 0)
  if place == stop then return text
  let next ← nextFirstByte (place + 1) stop
  repairFrom (← textPush text replacementChar) next next stop

@[export lean_decode_lossy_utf8]
def repairedText (bytes : Address) : BaseIO Address := do
  let start := arrayValues bytes
  repairFrom (← emptyText) start start (start + (← arraySize bytes))

@[export lean_byteslice_beq]
def bytePartsEqual (a b : Address) : BaseIO Bool := do
  let (a, b) := (← rowOfSlice a arrayValues, ← rowOfSlice b arrayValues)
  return a.size == b.size && (← compareBytes a.place b.place a.size) == 1

/-! ### Floating-point numbers -/

@[inline] def floatBytes : Address := 8
@[inline] def newFloats (size room : Address) : BaseIO Address := newRow .scalarArray floatBytes size room
def floatsWithRoom (x room : Address) : BaseIO Address := rowWithRoom .scalarArray floatBytes takesNothing x room
@[inline] def floatPlace (x index : Address) : Address := arrayValues x + index * floatBytes

@[export lean_mk_empty_float_array] def emptyFloats (room : Address) : BaseIO Address := do newFloats 0 (← sizeOfNat room)
@[export lean_float_array_size] def floatsSizeNat (x : Address) : BaseIO Address := arraySizeNat x

partial def unboxFloats (values floats index size : Address) : BaseIO Unit := do
  if index == size then return
  storeFloat (floatPlace floats index) (← unboxFloat (← arrayLent values index))
  unboxFloats values floats (index + 1) size

@[export lean_float_array_mk]
def floatsOfArray (values : Address) : BaseIO Address := do
  let size ← arraySize values
  let x ← newFloats size size
  unboxFloats values x 0 size
  drop values
  return x

partial def boxFloats (floats values index size : Address) : BaseIO Unit := do
  if index == size then return
  store (arrayPlace values index) (← boxFloat (← loadFloat (floatPlace floats index)))
  boxFloats floats values (index + 1) size

@[export lean_float_array_data]
def arrayOfFloats (floats : Address) : BaseIO Address := do
  let size ← arraySize floats
  let x ← newArray size size
  boxFloats floats x 0 size
  drop floats
  return x

@[inline] def floatAt (x index : Address) : BaseIO Float := loadFloat (floatPlace x index)
@[export lean_float_array_uget] def floatAtWide (x : Address) (index : USize) : BaseIO Float := floatAt x index.toAddress
@[export lean_float_array_fget] def floatAtNat (x index : Address) : BaseIO Float := floatAt x (smallValue index)
@[export lean_float_array_get]
def floatAtOr (x index : Address) : BaseIO Float := do if ← isIndex x index then floatAtNat x index else return 0

def setFloat (x index : Address) (value : Float) : BaseIO Address := do
  let x ← floatsWithRoom x (← arraySize x)
  storeFloat (floatPlace x index) value
  return x
@[export lean_float_array_uset]
def setFloatWide (x : Address) (index : USize) (value : Float) : BaseIO Address := setFloat x index.toAddress value
@[export lean_float_array_fset]
def setFloatNat (x index : Address) (value : Float) : BaseIO Address := setFloat x (smallValue index) value
@[export lean_float_array_set]
def setFloatOr (x index : Address) (value : Float) : BaseIO Address := do
  if ← isIndex x index then setFloatNat x index value else return x

@[export lean_float_array_push]
def pushFloat (x : Address) (value : Float) : BaseIO Address := do
  let size ← arraySize x
  let x ← floatsWithRoom x (size + 1)
  storeFloat (floatPlace x size) value
  setArraySize x (size + 1)
  return x

end Runtime
