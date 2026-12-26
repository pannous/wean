import wean.Runtime.Image

/-!
Lean's module files as this machine's objects, made in one pass: each object of a file stands after those it points to
(`LongForm.lean`). A map keeps where they went.
-/

namespace Runtime
open Backend.Layout

/-! ## Objects -/

def damaged : BaseIO Unit := stopWith "a module file is damaged: it holds what no such file can"

/-- The file that is read: its base and how far it goes, then for each word of 8 bytes the place here of the object that
begins there. Every object takes at least so much. -/
@[inline] def ownBaseAt : Nat := 8
@[inline] def ownExtentAt : Nat := 16
@[inline] def ownPlacesAt : Nat := 24

@[inline] def placeRow (own offset : Address) : Address := (own + offset >>> 1).past ownPlacesAt

def newOwn (base : UInt64) (extent : Address) : BaseIO Address := do
  let bytes := aligned (extent >>> 1)
  let own ← newRoom (bytes.past ownPlacesAt)
  store64 (own.past ownBaseAt) base
  store (own.past ownExtentAt) extent
  fill (placeRow own 0) 0 bytes
  return own

/-- Where the object went that a pointer of a file means: one of the file's own, or of a region it may point into. -/
def placeOf (own holder regions : Address) (pointer : UInt64) : BaseIO Address := do
  let offset := pointer - (← load64 (own.past ownBaseAt))
  if offset < lowerHalf (← load (own.past ownExtentAt)) then
    let place ← load (placeRow own offset.toAddress)
    if place != 0 then return place
  let place ← acrossRegions .here holder regions pointer
  if place == 0 then damaged
  return place.toAddress

/-- More than the objects of a file can take here: a word of 8 bytes is at most one of 4 and a number of 24. -/
@[inline] def mostBytes (size : Address) : Address := aligned ((size >>> 1) * 7)

/-- Room for an object that lasts, right after the one made before, in what is taken for the whole region. Its header
says how large it is where it can, as for every constructor. -/
@[inline] def newLasting (bytes other tag : Address) : BaseIO Address := do
  let x ← load regionEndAt
  store regionEndAt (x + aligned bytes)
  store32 x lasting.toUInt32
  store32 (x.past sizeAt) (headerOf (headerBytes bytes) other tag)
  return x

@[inline] def newLastingArray (bytes size other tag : Address) : BaseIO Address := do
  let x ← newLasting (arrayValuesAt.toAddress + bytes) other tag
  store (x.past arraySizeAt) size
  store (x.past arrayCapacityAt) size
  return x

/-- A number that is small only there. -/
def lastingNumber (value : UInt64) : BaseIO Address := do
  let count : Address := if value > low then 2 else 1
  let isEither := count == 1 && value.toAddress >= signedHalf
  let sign := if isEither then Sign.either else .natural
  let x ← newLasting ((limbRow (if isEither then 2 else count)).past limbsAt) sign.code Tag.bigNumber.code.toAddress
  setLimbCount x count
  setLimb (limbsOf x) 0 value
  if count == 2 then setLimb (limbsOf x) 1 (value >>> 32)
  if isEither then setLimb (limbsOf x) 1 (lowerHalf (negated value.toAddress))
  return x

/-- A value of a file. -/
@[inline] def valueOf (own holder regions : Address) (value : UInt64) : BaseIO Address := do
  if value &&& 1 == 1 then
    let number := value >>> 1
    if number < smallLimit.toUInt64 then return small number.toAddress
    return ← lastingNumber number
  if value == 0 then return 0
  placeOf own holder regions value

partial def takeValues (own holder regions source place stop : Address) : BaseIO Unit := do
  if place == stop then return
  store place (← valueOf own holder regions (← load64 source))
  takeValues own holder regions (source.past longBytes) (place.past wordBytes) stop

/-- Makes an object of the file into one of ours: where that lies, and in `rowAt` the bytes it took in the file. -/
def takeObject (own holder regions source : Address) : BaseIO Address := do
  let tag ← tagOf source
  let other ← otherOf source
  let ends (bytes : Address) : BaseIO Unit := store rowAt (aligned bytes)
  if tag < Tag.closure.code.toAddress then
    let bytes ← saidBytes source
    let scalars := (source + longWord other).past fieldsAt
    let scalarBytes := source + bytes - scalars
    let x ← newLasting ((word other).past fieldsAt + scalarBytes) other tag
    let stop := (x + word other).past fieldsAt
    takeValues own holder regions (source.past fieldsAt) (x.past fieldsAt) stop
    copy stop scalars scalarBytes
    ends bytes
    return x
  if isTag tag .closure then
    let fixed ← load16 (source.past longFixedAt)
    let x ← newLasting ((word fixed).past closureValuesAt) other tag
    store (x.past functionAt) (← load (source.past longFunctionAt))
    store16 (x.past arityAt) (← load16 (source.past longArityAt))
    store16 (x.past fixedAt) fixed
    let values := x.past closureValuesAt
    takeValues own holder regions (source.past longClosureValuesAt) values (values + word fixed)
    ends ((longWord fixed).past longClosureValuesAt)
    return x
  let size ← load (source.past longSizeAt)
  if isTag tag .array then
    let x ← newLastingArray (word size) size other tag
    let values := x.past arrayValuesAt
    takeValues own holder regions (source.past longValuesAt) values (values + word size)
    ends ((longWord size).past longValuesAt)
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
    let signed ← load32 (source.past longLimbCountAt)
    let isNegative := isBelowZero signed
    let longCount := (magnitudeOf signed).toAddress
    let limbs := source.past longLimbsAt
    let count ← trimmed limbs (longCount * 2)
    -- no natural number of 63 bits lies there so
    let isInteger := count <= 1 || count == 2 && (← load64 limbs) >>> 63 == 0
    let sign := if isNegative then Sign.negative else if isInteger then .positive else .natural
    let x ← newLasting ((limbRow count).past limbsAt) sign.code tag
    setLimbCount x count
    copy (limbsOf x) limbs (limbRow count)
    ends ((longWord longCount).past longLimbsAt)
    return x
  if isTag tag .structArray || isTag tag .handle then damaged
  let count ← fieldCount source tag
  let x ← newLasting ((word count).past fieldsAt) 0 tag
  takeValues own holder regions (source.past fieldsAt) (x.past fieldsAt) ((x + word count).past fieldsAt)
  ends ((longWord count).past fieldsAt)
  return x

/-- `map` is to lead to them from their places in the file. -/
partial def takeObjects (own map holder regions file offset stop : Address) : BaseIO Unit := do
  if offset >= stop then return
  let x ← takeObject own holder regions (file + offset)
  store (placeRow own offset) x
  noteObject .here map 0 x offset
  takeObjects own map holder regions file (offset + (← load rowAt)) stop

/-! ## Reading -/

partial def readFrom (file : UInt32) (place size : Address) : IO Unit := do
  if size == 0 then return
  let count ← readSome file place size
  if count == 0 then throw (.userError "the file ends too early")
  readFrom file (place + count) (size - count)

/-- The bytes of a file, after the header of a block of its own, and how many they are. -/
def readWhole (path : String) : IO (Address × Address) := do
  let file ← openFile path .read
  try
    let size := (← seek file 0 .stop).toAddress
    discard <| seek file 0 .start
    let block ← allocate (size.past fieldsAt) 0 0
    try readFrom file (block.past fieldsAt) size
    catch error =>
      release block
      throw error
    return (block, size)
  finally discard <| C.close file.toUInt64

/-- The maps of the regions that were read last, as the parts of a module point into the parts read just before them. -/
initialize lastMaps : IO.Ref (Array NonScalar) ← IO.mkRef #[]
/-- As many parts as one module may have before another of its parts. -/
def mostParts : Nat := 3

/-- Those of the last maps that belong to the last of the regions, in their order. -/
def mapsStillOf (regions : Address) : BaseIO Address := do
  let count ← arraySize regions
  let mut maps ← newArray 0 mostParts.toAddress
  for map in ← lastMaps.swap #[] do
    let map := addressOf map
    let start ← load (map.past mapStartAt)
    let isOf (back : Address) : BaseIO Bool := do
      if back > count then return false
      return (← regionStart (← regionAt regions (count - back))) == start
    if ← (List.range mostParts).anyM (isOf ·.succ.toAddress) then maps ← withMap maps map else drop map
  return maps

/-- Which program may take an extended file: the one that wrote it, for a function is its place in the program's table. -/
def programMark : IO String := return s!"{← programPath}#{← tableSize}#{← load Landmark.stamp.address.toAddress}"

/-- The mark behind the objects, after the places of the functions. -/
def markIn (place : Address) : BaseIO String := do
  let mark := place + 4 + longWord (← load32 place).toAddress
  return valueAt (← textOf (mark + 16) (← load32 (mark + 12)).toAddress)

/-- A region with its root. -/
def newRegion (path : String) (start size file root : Address) : BaseIO (NonScalar × NonScalar) := do
  let region ← newConstructor 0 2 (3 * usizeBytes.toAddress + 1)
  store (fieldPlace region 0) (addressOf path)
  store (fieldPlace region 1) (start + root)
  store64 (fieldPlace region regionSizeField) size.toUInt64
  store64 (fieldPlace region regionFileField) file.toUInt64
  store64 (fieldPlace region regionRootField) root.toUInt64
  store8 (fieldPlace region regionMappedField) 0
  return (← valueNow (start + root), ← valueNow region)

/-- Where the objects of a file are made: at the end of the heap, or right after others that lie elsewhere. -/
inductive Room where
  | heap
  | after (start : Address)

/-- What the bytes of a file at `file` say of it: its form, and where its objects end. -/
def headOf (name : String) (file size : Address) : IO (Form × Address) := do
  let refuse (why : String) : IO Unit := throw (.userError s!"failed to read file '{name}', {why}")
  if size < Form.plain.objectsAt.toAddress then refuse "invalid header"
  let mark ← load64 file
  let version ← load8 (file.past fileVersionAt)
  if (mark ^^^ fileMark) &&& (fileMarkMask &&& 0xffffffffff) != 0 then refuse "invalid header"
  if (mark ^^^ fileMark) &&& fileMarkMask != 0 || !(version == Form.plain.version || version == Form.extended.version) then
    refuse "incompatible header"
  let form := if version == Form.extended.version then Form.extended else .plain
  match form with
    | .plain => return (form, size)
    | .extended =>
      let stop := (← load (file.past fileHeaderBytes)).past form.rootAt
      let mark ← markIn (file + stop)
      if (← load32 (file + stop)) != 0 && mark != (← programMark) then
        refuse s!"library required for closure relocation is not loaded in this process: '{mark}'"
      return (form, stop)

/-- Makes the objects of a file, which may point into those of `regions`. -/
def makeRegion (name : String) (regions : Address) (goes : Room) : IO (NonScalar × NonScalar) := do
  let (block, size) ← readWhole name
  let file := block.past fieldsAt
  let (form, stop) ← try headOf name file size
    catch error =>
      release block
      throw error
  let base ← load64 (file.past fileBaseAt)
  let maps ← mapsStillOf regions
  let holder ← newReference maps
  let regions ← regionsBy .here regions
  let room := mostBytes size
  let own ← newOwn base size
  let map ← newMap .here 0 size base
  let start ← match goes with
    | .heap => extend room
    | .after start => pure start
  store (map.past mapStartAt) start
  store regionEndAt start
  takeObjects own map holder regions file form.objectsAt.toAddress stop
  let root ← valueOf own holder regions (← load64 (file.past form.rootAt))
  let end_ ← load regionEndAt
  store (map.past mapStopAt) end_
  if goes matches .heap then giveBack end_ (start + room)
  release own
  let maps ← loadKept (held holder)
  drop holder
  drop regions
  lastMaps.set (valueAt (← withMap maps map))
  release block
  newRegion name start (end_ - start) (fileWord base form) (root - start)

/-! ### Where the objects of a file are ours -/

/-- A file that lies in the memory: the base that its pointers are counted from, where it begins and how large it is, and the
regions that it may point into. -/
structure Moved where
  base : UInt64
  start : Address
  size : Address
  holder : Address
  regions : Address

/-- A value of a file, as it is to be here. -/
@[inline] def movedValue (moved : Moved) (value : UInt64) : BaseIO Address := do
  if value &&& 1 == 1 || value == 0 then return value.toAddress
  let distance := value - moved.base
  if distance < moved.size.toUInt64 then return moved.start + distance.toAddress
  let place ← acrossRegions .here moved.holder moved.regions value
  if place == 0 then damaged
  return place.toAddress

partial def moveValues (moved : Moved) (place stop : Address) : BaseIO Unit := do
  if place == stop then return
  store place (← movedValue moved (← load64 place))
  moveValues moved (place.past wordBytes) stop

partial def moveObjects (moved : Moved) (x stop : Address) : BaseIO Unit := do
  if x >= stop then return
  let tag ← tagOf x
  if isTag tag .structArray || isTag tag .handle then damaged
  if isTag tag .bigNumber then store64 (x.past limbsPlaceAt) (limbsOf x).toUInt64
  let start := x + fieldsStart tag
  moveValues moved start (start + word (← fieldCount x tag))
  moveObjects moved (x + (← longBytesOf x)) stop

/-- Moves the objects of a file to where they are read, which may point into those of `regions`. -/
def moveRegion (name : String) (regions : Address) (goes : Room) : IO (NonScalar × NonScalar) := do
  let file ← openFile name .read
  try
    let size := (← seek file 0 .stop).toAddress
    discard <| seek file 0 .start
    let start ← match goes with
      | .heap => extend size
      | .after start => pure start
    let (form, stop) ← try
        readFrom file start size
        headOf name start size
      catch error =>
        if goes matches .heap then giveBack start (start + aligned size)
        throw error
    let regions ← regionsBy .here regions
    let moved := { base := ← load64 (start.past fileBaseAt), start, size, holder := nothing, regions }
    moveObjects moved (start.past form.objectsAt) (start + stop)
    let root ← movedValue moved (← load64 (start.past form.rootAt))
    drop regions
    newRegion name start size (fileWord moved.base form) (root - start)
  finally discard <| C.close file.toUInt64

@[inline] def takeRegion (name : String) (regions : Address) (goes : Room := .heap) : IO (NonScalar × NonScalar) :=
  (by_width makeRegion moveRegion) name regions goes

@[export lean_compacted_region_read]
def readRegion (path regions : Address) : IO (NonScalar × NonScalar) := do
  let name ← borrowed path
  if let some { start, size, file, root, .. } ← inImage? name then return ← newRegion name start size file root
  takeRegion name regions

/-- Gives a region's memory back. -/
@[export lean_compacted_region_free]
def freeRegion (region : Address) : IO Unit := do
  let start ← regionStart region
  if ← isInImage start then
    drop region
    return
  let size ← fieldOf region regionSizeField
  -- the root lies in the memory that goes: who still holds the region must not come upon it
  store (fieldPlace region 1) nothing
  lastMaps.set (← (← lastMaps.swap #[]).filterM fun map => placed map fun map => return (← load (map.past mapStartAt)) != start)
  giveBack start (start + aligned size)
  drop region

end Runtime
