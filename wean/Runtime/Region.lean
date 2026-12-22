import Runtime.File
import Runtime.Nat

/-!
Lean's module files (`.olean`, `.ir` and their parts), which hold objects as they lie in the memory of a machine of 64
bits. They are made into this machine's objects in one pass, for in a file each object stands after those it points to.

A file says at which address it wants to lie, and its pointers are counted from there. The parts of a module point into
the parts before them, so for each part a table keeps where its objects went (by half their offset, which leaves the
room of the file's header to that of the table), until a part of the same or a lower place
is read.
-/

namespace Runtime
open Backend.Layout

/-! ## The file -/

/-- `olean` and the version of the format; a later one may hold functions, which only the program that wrote them has. -/
@[inline] def fileMark : UInt64 := 0x026e61656c6f
@[inline] def fileMarkBits : UInt64 := 0xffffffffffff
/-- Whether big numbers lie as GMP has them. -/
@[inline] def fileFlagsAt : Nat := 6
@[inline] def fileBaseAt : Nat := 80
@[inline] def fileRootAt : Nat := 88
@[inline] def fileObjectsAt : Nat := 96

@[inline] def longBytes : Nat := 8
/-- In an array or a text: its size, for how much there is room, and the values; a text has its length before them. -/
@[inline] def longSizeAt : Nat := 8
@[inline] def longValuesAt : Nat := 24
@[inline] def longTextLengthAt : Nat := 24
@[inline] def longTextBytesAt : Nat := 32
/-- In a big number: how many limbs of 64 bits, less than zero for a negative number, and the limbs. -/
@[inline] def longLimbCountAt : Nat := 12
@[inline] def longLimbsAt : Nat := 24

/-! ## The parts of a module -/

/-- A part: the address it wants, the bytes of its file, its table or zero, and the number that its region bears. -/
@[inline] def partBytes : Nat := 24
@[inline] def partSizeAt : Nat := 8
@[inline] def partTableAt : Nat := 12
@[inline] def partNumberAt : Nat := 16
/-- As many parts as one module may have; after them lies the number of the last region. -/
@[inline] def mostParts : Nat := 4

@[inline] def partPlace (parts index : Address) : Address := parts + index * partBytes.toUSize
@[inline] def lastNumberAt (parts : Address) : Address := partPlace parts mostParts.toUSize

partial def clear (place stop : Address) : BaseIO Unit := do
  if place == stop then return
  store place 0
  clear (place.past wordBytes) stop

def knownParts : BaseIO Address := do
  let known ← load partsAt
  if known != 0 then return known
  let parts := (← allocate (fieldsAt + partBytes * mostParts + wordBytes).toUSize 0 0).past fieldsAt
  clear parts (lastNumberAt parts + word 1)
  store partsAt parts
  return parts

/-- Gives the tables of the parts from `index` on back. -/
partial def forgetParts (parts index : Address) : BaseIO Unit := do
  if index == mostParts.toUSize then return
  let part := partPlace parts index
  let table ← load (part.past partTableAt)
  if table != 0 then
    release table
    store (part.past partTableAt) 0
  forgetParts parts (index + 1)

/-! ## Objects -/

def damaged : BaseIO Unit := stopWith "a module file is damaged: it holds what no such file can"

/-- Where the object went that a pointer of a file means, by the part it lies in. -/
partial def placeOf (first part : Address) (pointer : UInt64) : BaseIO Address := do
  let offset := pointer - (← load64 part)
  if offset < (← load (part.past partSizeAt)).toUInt64 then
    let place ← load ((← load (part.past partTableAt)) + offset.toUSize >>> 1)
    if place == 0 then damaged
    return place
  if part == first then
    damaged
    return 0
  placeOf first (part - partBytes.toUSize) pointer

/-- A value of a file. A number that is small only with 64 bits becomes a big one; a negative integer lies there as such
a number too and cannot be told from it. -/
@[inline] def valueOf (first part : Address) (value : UInt64) : BaseIO Address := do
  if value &&& 1 == 1 then
    let number := value >>> 1
    if number < smallLimit.toUInt64 then return small number.toUSize
    let big ← natOfLong number
    store big lasting.toUSize
    return big
  if value == 0 then return 0
  placeOf first part value

partial def takeValues (first part source place stop : Address) : BaseIO Unit := do
  if place == stop then return
  store place (← valueOf first part (← load64 source))
  takeValues first part (source.past longBytes) (place.past wordBytes) stop

/-- More bytes than an object's header can say. -/
@[inline] def headerLimit : Address := 0x10000

/-- Room for an object that lasts. Its header says how large it is where it can, as for every constructor. -/
@[inline] def newLasting (bytes other tag : Address) : BaseIO Address := do
  let bytes := aligned bytes
  let x ← extend bytes
  store x lasting.toUSize
  store (x.past sizeAt) ((if bytes < headerLimit then bytes else 0) ||| other <<< 16 ||| tag <<< 24)
  return x

@[inline] def newLastingArray (bytes size other tag : Address) : BaseIO Address := do
  let x ← newLasting (arrayValuesAt.toUSize + bytes) other tag
  store (x.past arraySizeAt) size
  store (x.past arrayCapacityAt) size
  return x

/-- Makes an object of the file into one of ours: where that lies, and in `rowAt` the bytes it took in the file. -/
def takeObject (first part source : Address) : BaseIO Address := do
  let tag ← tagOf source
  let other ← otherOf source
  let ends (bytes : Address) : BaseIO Unit := store rowAt (aligned bytes)
  if tag < Tag.closure.code.toUSize then
    let bytes ← load16 (source.past sizeAt)
    let scalars := (source + other * longBytes.toUSize).past fieldsAt
    let scalarBytes := source + bytes - scalars
    let x ← newLasting ((word other).past fieldsAt + scalarBytes) other tag
    let stop := (x + word other).past fieldsAt
    takeValues first part (source.past fieldsAt) (x.past fieldsAt) stop
    copy stop scalars scalarBytes
    ends bytes
    return x
  let size ← load (source.past longSizeAt)
  if isTag tag .array then
    let x ← newLastingArray (word size) size other tag
    let values := x.past arrayValuesAt
    takeValues first part (source.past longValuesAt) values (values + word size)
    ends ((size * longBytes.toUSize).past longValuesAt)
    return x
  if isTag tag .scalarArray then
    let bytes := size * other
    let x ← newLastingArray bytes size other tag
    copy (x.past arrayValuesAt) (source.past longValuesAt) bytes
    ends (bytes.past longValuesAt)
    return x
  if isTag tag .string then
    let x ← newLasting (size.past textBytesAt) other tag
    store (x.past textSizeAt) size
    store (x.past textCapacityAt) size
    store (x.past textLengthAt) (← load (source.past longTextLengthAt))
    copy (x.past textBytesAt) (source.past longTextBytesAt) size
    ends (size.past longTextBytesAt)
    return x
  if isTag tag .bigNumber then
    let signed ← load (source.past longLimbCountAt)
    let isNegative := signed >= 0x80000000
    let count := (if isNegative then 0 - signed else signed) * 2
    let limbs := source.past longLimbsAt
    let x ← newLasting (limbsAt.toUSize + word count) (if isNegative then 1 else 0) tag
    store (x.past limbCountAt) (← trimmed limbs count)
    copy (x.past limbsAt) limbs (word count)
    ends (limbs + word count - source)
    return x
  unless isTag tag .thunk || isTag tag .task || isTag tag .reference do damaged
  let count ← fieldCount source tag
  let x ← newLasting ((word count).past fieldsAt) 0 tag
  takeValues first part (source.past fieldsAt) (x.past fieldsAt) ((x + word count).past fieldsAt)
  ends ((count * longBytes.toUSize).past fieldsAt)
  return x

partial def takeObjects (first part table file offset stop : Address) : BaseIO Unit := do
  if offset >= stop then return
  store (table + offset >>> 1) (← takeObject first part (file + offset))
  takeObjects first part table file (offset + (← load rowAt)) stop

/-! ## Reading -/

partial def readFrom (file place size : Address) : IO Unit := do
  if size == 0 then return
  let count ← readSome file place size
  if count == 0 then throw (.userError "the file ends too early")
  readFrom file (place + count) (size - count)

/-- The bytes of a file, after the header of a block of its own, and how many they are. -/
def readWhole (path : String) : IO (Address × Address) := do
  let file ← openFile path .read
  try
    let size := (← seek file 0 .stop).toUSize
    discard <| seek file 0 .start
    let block ← allocate (size.past fieldsAt) 0 0
    try readFrom file (block.past fieldsAt) size
    catch error =>
      release block
      throw error
    return (block, size)
  finally discard <| C.close file.toUInt64

/-- The region's fields after its file and its root, all of a word: the bytes it takes here, its number, and how far its
root is from its start. -/
@[inline] def regionSizeField : Address := 2
@[inline] def regionNumberField : Address := 3
@[inline] def regionRootField : Address := 4

/-- Whether the regions a part points into are the parts read last. -/
partial def areKnown (parts dependencies index count : Address) : BaseIO Bool := do
  if index == count then return true
  let part := partPlace parts index
  let region ← load ((dependencies + word index).past arrayValuesAt)
  if (← load (part.past partTableAt)) == 0 then return false
  if (← load (part.past partNumberAt)) != (← fieldOf region regionNumberField) then return false
  areKnown parts dependencies (index + 1) count

@[export lean_compacted_region_read]
def readRegion (path dependencies : Address) : IO (NonScalar × NonScalar) := do
  let name ← borrowed path
  let refuse (why : String) : IO Unit := throw (.userError s!"failed to read file '{name}', {why}")
  let parts ← knownParts
  let index ← load (dependencies.past arraySizeAt)
  if index >= mostParts.toUSize then refuse "it depends on too many regions"
  unless ← areKnown parts dependencies 0 index do refuse "it depends on regions other than those read just before it"
  let (block, size) ← readWhole name
  let file := block.past fieldsAt
  let isMarked ← if size < fileObjectsAt.toUSize then pure false else
    pure ((← load64 file) &&& fileMarkBits == fileMark)
  if !isMarked || (← load8 (file.past fileFlagsAt)) != 1 then
    release block
    refuse (if isMarked then "incompatible header" else "invalid header")
  forgetParts parts index
  let part := partPlace parts index
  let table ← allocate (aligned (size >>> 1)) 0 0
  clear (table.past fieldsAt) (table + aligned (size >>> 1))
  let number := (← load (lastNumberAt parts)) + 1
  store (lastNumberAt parts) number
  store64 part (← load64 (file.past fileBaseAt))
  store (part.past partSizeAt) size
  store (part.past partTableAt) table
  store (part.past partNumberAt) number
  let start ← extend 0
  takeObjects parts part table file fileObjectsAt.toUSize size
  let root ← valueOf parts part (← load64 (file.past fileRootAt))
  release block
  let region ← newConstructor 0 2 (word 3 + 1)
  keep path
  store (fieldPlace region 0) path
  store (fieldPlace region 1) root
  store (fieldPlace region regionSizeField) ((← extend 0) - start)
  store (fieldPlace region regionNumberField) number
  store (fieldPlace region regionRootField) (root - start)
  store8 (fieldPlace region 5) 0
  return (← valueNow root, ← valueNow region)

/-- Gives a region's memory back if nothing was made after it; else that stays taken. -/
@[export lean_compacted_region_free]
def freeRegion (region : Address) : IO Unit := do
  let start := (← fieldOf region 1) - (← fieldOf region regionRootField)
  if start + (← fieldOf region regionSizeField) == (← extend 0) then store topAt.toUSize start
  drop region

end Runtime
