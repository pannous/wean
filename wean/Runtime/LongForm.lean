import wean.Runtime.File
import wean.Runtime.Sharing

/-!
The form of Lean's module files (`.olean`, `.ir` and their parts, lean/src/runtime/compact.cpp): objects as they lie in
the memory of a machine of 64 bits, each after those it points to. `Region.lean` makes them into this machine's objects,
`Compact.lean` writes them. With wide addresses they are this machine's objects already, and only their pointers change.

A file says at which address it wants to lie, its base, and its pointers are counted from there. A region is what was
made of a file: its objects lie one after another in the same order as there, so that the place of an object here gives
its place in the file and the other way round. With wide addresses it is the whole file, from its first byte on.
-/

namespace Runtime
open Backend.Layout

/-! ## The file -/

/-- `olean`, the version of the format and the flag for big numbers as GMP has them. -/
@[inline] def fileMark : UInt64 := 0x01006e61656c6f
@[inline] def fileMarkMask : UInt64 := 0xff00ffffffffff
@[inline] def fileVersionAt : Nat := 5
@[inline] def fileBaseAt : Nat := 80
@[inline] def fileHeaderBytes : Nat := 88

/-- An extended file may hold functions, which only the program that wrote it has. It says how long its objects with
their root are, for more follows them. -/
inductive Form where
  | plain | extended
  deriving BEq

@[inline] def Form.version : Form → Address
  | .plain => 2
  | .extended => 3
/-- Where the word of the root is; the objects follow it. -/
@[inline] def Form.rootAt : Form → Nat
  | .plain => fileHeaderBytes
  | .extended => fileHeaderBytes + 8
@[inline] def Form.objectsAt (form : Form) : Nat := form.rootAt + 8

/-- Bases are multiples of what the system maps at once. -/
@[inline] def baseShift : UInt64 := 16

/-! ## Objects -/

@[inline] def longBytes : Nat := 8
/-- In an array or a text: its size, for how much there is room, and the values; a text has its length before them. -/
@[inline] def longSizeAt : Nat := 8
@[inline] def longCapacityAt : Nat := 16
@[inline] def longValuesAt : Nat := 24
@[inline] def longTextLengthAt : Nat := 24
@[inline] def longTextBytesAt : Nat := 32
/-- In a big number: for how many limbs of 64 bits there is room, how many there are, less than zero for a negative
number, where they are, and they themselves. -/
@[inline] def longLimbRoomAt : Nat := 8
@[inline] def longLimbCountAt : Nat := 12
@[inline] def longLimbsPlaceAt : Nat := 16
@[inline] def longLimbsAt : Nat := 24
/-- In a closure: its function, how many arguments that takes, how many are here, and these. -/
@[inline] def longFunctionAt : Nat := 8
@[inline] def longArityAt : Nat := 16
@[inline] def longFixedAt : Nat := 18
@[inline] def longClosureValuesAt : Nat := 24

@[inline] def longWord (index : Address) : Address := index * longBytes.toAddress

/-- The bytes of a constructor that are no pointers; both forms have as many. -/
@[inline] def scalarBytesOf (x fields : Address) : BaseIO Address := return (← saidBytes x) - (word fields).past fieldsAt

/-! ### Numbers

Small natural numbers have 63 bits there and small integers 32, with the same bits as a natural number. -/

@[inline] def longSmall (value : UInt64) : UInt64 := value <<< 1 ||| 1
@[inline] def lowerHalf (value : Address) : UInt64 := value.toUInt64
@[inline] def signedHalf : Address := 0x80000000

/-- The word of a big number that is a small one there; zero for another. -/
def longWordOf (big : Address) : BaseIO UInt64 := do
  if by_width false true then return 0
  let other ← otherOf big
  let count ← limbCount big
  if isSign other .natural || isSign other .either then
    if count > 2 then return 0
    let value ← lowLong big
    return if value >>> 63 == 0 then longSmall value else 0
  if count > 1 then return 0
  let value := (← load32 (limbsOf big)).toAddress
  if isSign other .positive then return if value < signedHalf then longSmall (lowerHalf value) else 0
  return if value <= signedHalf then longSmall (lowerHalf (negated value)) else 0

/-! ### Sizes -/

/-- The bytes of an object in a file; zero for a number that is no object there. -/
def longBytesOf (x : Address) : BaseIO Address := do
  let tag ← tagOf x
  let bytes ← if tag < Tag.closure.code.toAddress then
      let fields ← otherOf x
      pure ((longWord fields).past fieldsAt + (← scalarBytesOf x fields))
    else if isTag tag .array then pure ((longWord (← arraySize x)).past longValuesAt)
    else if isTag tag .scalarArray then pure (((← arraySize x) * (← otherOf x)).past longValuesAt)
    else if isTag tag .string then pure ((← load (x.past textSizeAt)).past longTextBytesAt)
    else if isTag tag .bigNumber then
      if (← longWordOf x) != 0 then return 0
      pure ((longWord (((← limbCount x) + 1) >>> 1)).past longLimbsAt)
    else if isTag tag .closure then pure ((longWord (← load16 (x.past fixedAt))).past longClosureValuesAt)
    else if isTag tag .thunk || isTag tag .task then pure ((longWord 2).past fieldsAt)
    else pure ((longWord 1).past fieldsAt)
  return aligned bytes

/-- The bytes of an object of a region here. -/
def lastingBytesOf (x : Address) : BaseIO Address := do
  let said ← saidBytes x
  if said != 0 then return aligned said
  let (start, size) ← bodyOf x (← tagOf x)
  let closing := if isTag (← tagOf x) .string then 1 else 0
  return aligned (start + size + closing - x)

/-! ## Regions -/

/-- After a region's file and its root there are numbers of type `USize`, which take a word or two; this is where they begin. -/
@[inline] def regionNumberField (index : Nat) : Address := (2 + index * (usizeBytes / wordBytes)).toAddress
/-- The bytes the region takes here, what its file is, and how far its root is from its start. -/
@[inline] def regionSizeField : Address := regionNumberField 0
@[inline] def regionFileField : Address := regionNumberField 1
@[inline] def regionRootField : Address := regionNumberField 2
/-- One byte. -/
@[inline] def regionMappedField : Address := regionNumberField 3

/-- The base and the form of a region's file in a word. A wide one is the base itself, as Lean's: the form says where the objects
begin, and what is counted from the file's own beginning does not ask for that. -/
@[inline] def fileWord : UInt64 → Form → Address :=
  by_width (fun base form => (base >>> baseShift).toAddress <<< 1 ||| (if form == .extended then 1 else 0)) (fun base _ => base)

structure Region where
  start : Address
  size : Address
  base : UInt64
  form : Form

@[inline] def regionStart (region : Address) : BaseIO Address := return (← fieldOf region 1) - (← fieldOf region regionRootField)
@[inline] def regionBase (region : Address) : BaseIO UInt64 :=
  by_width (return lowerHalf ((← fieldOf region regionFileField) >>> 1) <<< baseShift) (fieldOf region regionFileField)

def regionOf (region : Address) : BaseIO Region := return {
  start := ← regionStart region
  size := ← fieldOf region regionSizeField
  base := ← regionBase region
  form := if (← fieldOf region regionFileField) &&& 1 == 1 then .extended else .plain }

@[inline] def regionAt (regions index : Address) : BaseIO Address := load (arrayPlace regions index)

/-! ## Maps

A map tells for each object of a region from its place here the place in the file, or the other way round. It has a row for
each block of places, with both places of the first object that begins there; from that one the way goes from object to
object. Maps stand in an array by where their places begin. With wide addresses there are none: an object of a region is as far
from its beginning as from that of the file. -/

inductive MapSide where
  | here | there

/-- Where its places begin, how far they go, where its region begins and ends, the base of the file, and the rows. -/
@[inline] def mapKeyAt : Nat := 8
@[inline] def mapExtentAt : Nat := 16
@[inline] def mapStartAt : Nat := 20
@[inline] def mapStopAt : Nat := 24
@[inline] def mapBaseAt : Nat := 32
@[inline] def mapRowsAt : Nat := 40

@[inline] def blockShift : Address := 7

/-- In a row: the place here, zero where no object begins, and the place in the file. -/
@[inline] def mapRow (map offset : Address) : Address := (map + (offset >>> blockShift) <<< 3).past mapRowsAt

/-- In a file an object takes at most twice the bytes. -/
@[inline] def mostFileBytes (size : Address) : Address := 2 * size + Form.extended.objectsAt.toAddress

/-- A map without rows; `size` is the most that the region has here. -/
def newMap (side : MapSide) (start size : Address) (base : UInt64) : BaseIO Address := do
  let (key, extent) := match side with
    | .here => (base, mostFileBytes size)
    | .there => (lowerHalf start, size)
  let bytes := (extent >>> blockShift + 1) <<< 3
  let map ← newRoom (bytes.past mapRowsAt)
  store64 (map.past mapKeyAt) key
  store (map.past mapExtentAt) extent
  store (map.past mapStartAt) start
  store (map.past mapStopAt) (start + size)
  store64 (map.past mapBaseAt) base
  fill (map.past mapRowsAt) 0 bytes
  return map

/-- The place of an object by which the map finds it. -/
@[inline] def keyPlace (side : MapSide) (start x offset : Address) : Address :=
  match side with
  | .here => offset
  | .there => x - start

/-- Tells a map of the next object. -/
@[inline] def noteObject (side : MapSide) (map start x offset : Address) : BaseIO Unit := do
  let row := mapRow map (keyPlace side start x offset)
  if (← load row) == 0 then
    store row x
    store (row.past wordBytes) offset

partial def noteObjects (side : MapSide) (map start x stop offset : Address) : BaseIO Unit := do
  if x >= stop then return
  let bytes ← longBytesOf x
  if bytes != 0 then noteObject side map start x offset
  noteObjects side map start (x + (← lastingBytesOf x)) stop (offset + bytes)

def mapOf (side : MapSide) (region : Region) : BaseIO Address := do
  let map ← newMap side region.start region.size region.base
  noteObjects side map region.start region.start (region.start + region.size) region.form.objectsAt.toAddress
  return map

/-- From the object `x`, which lies at `offset` in the file, on to the one with this key: its other place, or zero. -/
partial def soughtFrom (side : MapSide) (map key x offset : Address) : BaseIO UInt64 := do
  if x >= (← load (map.past mapStopAt)) then return 0
  let place := keyPlace side (← load (map.past mapStartAt)) x offset
  if place > key then return 0
  let bytes ← longBytesOf x
  if place == key && bytes != 0 then
    match side with
    | .here => return lowerHalf x
    | .there => return (← load64 (map.past mapBaseAt)) + lowerHalf offset
  soughtFrom side map key (x + (← lastingBytesOf x)) (offset + bytes)

def mappedBy (side : MapSide) (map : Address) (place : UInt64) : BaseIO UInt64 := do
  let key := place - (← load64 (map.past mapKeyAt))
  if key >= lowerHalf (← load (map.past mapExtentAt)) then return 0
  let row := mapRow map key.toAddress
  let x ← load row
  if x == 0 then return 0
  soughtFrom side map key.toAddress x (← load (row.past wordBytes))

/-- How many of the items from `low` to `high` begin at `place` or before it, where they stand by what `begin?` says. -/
@[specialize] partial def beginsBefore (begin? : Address → BaseIO UInt64) (items low high : Address) (place : UInt64) :
    BaseIO Address := do
  if low == high then return low
  let middle := (low + high) >>> 1
  if (← begin? (← load (arrayPlace items middle))) <= place then beginsBefore begin? items (middle + 1) high place
  else beginsBefore begin? items low middle place

/-- The last item that begins at `place` or before it; zero for none. -/
@[specialize] def lastBefore (begin? : Address → BaseIO UInt64) (items : Address) (place : UInt64) : BaseIO Address := do
  let count ← beginsBefore begin? items 0 (← arraySize items) place
  if count == 0 then return 0
  load (arrayPlace items (count - 1))

/-- What the maps have for a place; zero for nothing. -/
def lookedUp (side : MapSide) (maps : Address) (place : UInt64) : BaseIO UInt64 := do
  let map ← lastBefore (fun map => load64 (map.past mapKeyAt)) maps place
  if map == 0 then return 0
  mappedBy side map place

/-- Moves the map at `index` before those that begin after it. -/
partial def settleMap (maps index : Address) : BaseIO Unit := do
  if index == 0 then return
  let (place, before) := (arrayPlace maps index, arrayPlace maps (index - 1))
  let (map, other) := (← load place, ← load before)
  if (← load64 (other.past mapKeyAt)) <= (← load64 (map.past mapKeyAt)) then return
  store before map
  store place other
  settleMap maps (index - 1)

/-- Takes both. -/
def withMap (maps map : Address) : BaseIO Address := do
  let maps ← arrayPush maps map
  settleMap maps ((← arraySize maps) - 1)
  return maps

/-- Where a region's places begin. -/
def regionBegin (side : MapSide) (region : Address) : BaseIO UInt64 :=
  match side with
  | .here => regionBase region
  | .there => return lowerHalf (← regionStart region)

/-- The regions by where their places begin; the array given stays as it is. -/
def regionsBy (side : MapSide) (regions : Address) : BaseIO Address := do
  let begin? (region : NonScalar) : UInt64 := answerOf (placed region (regionBegin side))
  return addressOf ((← borrowed (α := Array NonScalar) regions).qsort fun one other => begin? one < begin? other)

partial def isMapped (maps index start : Address) : BaseIO Bool := do
  if index == 0 then return false
  let index := index - 1
  if (← load ((← load (arrayPlace maps index)).past mapStartAt)) == start then return true
  isMapped maps index start

/-- The same as `acrossByMaps`, where objects lie in a region as in its file. -/
def acrossByDistance (side : MapSide) (_holder regions : Address) (place : UInt64) : BaseIO UInt64 := do
  let region ← lastBefore (regionBegin side) regions place
  if region == 0 then return 0
  let distance := place - (← regionBegin side region)
  if distance >= lowerHalf (← fieldOf region regionSizeField) then return 0
  let other : MapSide := match side with | .here => .there | .there => .here
  return (← regionBegin other region) + distance

/-- What a place in one of the regions means on the other side. `holder` keeps the maps made so far, and gets that of the
place's region if it lacks it. The regions stand as `regionsBy` that side has them. -/
def acrossByMaps (side : MapSide) (holder regions : Address) (place : UInt64) : BaseIO UInt64 := do
  let maps ← load (held holder)
  let known ← lookedUp side maps place
  if known != 0 then return known
  let region ← lastBefore (regionBegin side) regions place
  if region == 0 then return 0
  let region ← regionOf region
  if side matches .there && place >= lowerHalf (region.start + region.size) then return 0
  if ← isMapped maps (← arraySize maps) region.start then return 0
  let map ← mapOf side region
  store (held holder) nothing
  store (held holder) (← withMap maps map)
  mappedBy side map place

@[inline] def acrossRegions : MapSide → Address → Address → UInt64 → BaseIO UInt64 := by_width acrossByMaps acrossByDistance

end Runtime
