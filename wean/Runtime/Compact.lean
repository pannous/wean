import wean.Runtime.Region

/-!
Values as Lean's module files, byte for byte as Lean writes them (`LongForm.lean`, lean/src/runtime/compact.cpp): each
object after those it points to, these in their order, and of equal objects only the first.

What is written to one file after another stays in one row of bytes, so that a later part points into an earlier one.
-/

namespace Runtime
open Backend.Layout

/-! ## The compactor

A constructor with these fields; the last ones are no pointers. -/

/-- Where the objects written so far lie in the row, by their place here. -/
@[inline] def placesField : Address := 0
/-- The same objects by their bytes in the row. -/
@[inline] def onesField : Address := 1
@[inline] def rowField : Address := 2
/-- The values written so far: they are held, for the places of what is freed would be used again. -/
@[inline] def valuesField : Address := 3
/-- The maps of the regions that are pointed into, and those regions. -/
@[inline] def mapsField : Address := 4
@[inline] def regionsField : Address := 5
/-- Where in the row the functions of closures lie. -/
@[inline] def functionsField : Address := 6
@[inline] def compactorFields : Address := 7
@[inline] def rowEndField : Address := 7
@[inline] def refusalField : Address := 8
@[inline] def formField : Address := 9
/-- Two words. -/
@[inline] def baseField : Address := 10

inductive Refusal where
  | function | handle

def Refusal.text : Refusal → String
  | .function => "Closures cannot be compacted (unless explicitly calling `CompactedRegion.save (allowClosures := true)`). \
      One possible cause of this error is trying to store a function in a persistent environment extension."
  | .handle => "external objects cannot be compacted"

@[inline] def refuseObject (compactor : Address) (refusal : Refusal) : BaseIO Unit :=
  store (fieldPlace compactor refusalField) refusal.ctorIdx.toAddress

@[inline] def firstRow : Address := 0x10000

@[inline] def rowPlace (compactor offset : Address) : BaseIO Address := return ((← fieldOf compactor rowField) + offset).past fieldsAt
@[inline] def rowEnd (compactor : Address) : BaseIO Address := fieldOf compactor rowEndField
@[inline] def baseOf (compactor : Address) : BaseIO UInt64 := load64 (fieldPlace compactor baseField)
@[inline] def pointerTo (compactor offset : Address) : BaseIO UInt64 := return (← baseOf compactor) + lowerHalf offset

/-- Zeros after all that is in the row: where they lie now. -/
partial def reserve (compactor bytes : Address) : BaseIO Address := do
  let bytes := aligned bytes
  let row ← fieldOf compactor rowField
  let stop ← rowEnd compactor
  if (stop + bytes).past fieldsAt > (← roomOf row) then
    let wider ← newRoom (2 * (← roomOf row))
    copy (wider.past fieldsAt) (row.past fieldsAt) stop
    store (fieldPlace compactor rowField) wider
    release row
    return ← reserve compactor bytes
  let place ← rowPlace compactor stop
  fill place 0 bytes
  store (fieldPlace compactor rowEndField) (stop + bytes)
  return place

def newCompactor (base : UInt64) (regions : Address) (form : Form) : BaseIO Address := do
  let compactor ← newConstructor 0 compactorFields (word 5)
  store (fieldPlace compactor placesField) (← newTable)
  store (fieldPlace compactor onesField) (← newTable)
  store (fieldPlace compactor rowField) (← newRoom firstRow)
  store (fieldPlace compactor valuesField) (← newArray 0 1)
  store (fieldPlace compactor mapsField) (← newReference (← newArray 0 1))
  store (fieldPlace compactor regionsField) (← regionsBy .there regions)
  store (fieldPlace compactor functionsField) (← newArray 0 1)
  store (fieldPlace compactor rowEndField) 0
  store (fieldPlace compactor formField) form.version
  store64 (fieldPlace compactor baseField) base
  return compactor

/-! ## One object -/

/-- The header of an object in the row; what may be large does not say its bytes there. -/
@[inline] def writeHeader (place said other tag : Address) : BaseIO Unit :=
  store32 (place.past sizeAt) (headerOf said other tag)
@[inline] def notSaid : Address := 1

/-- Remembers the object at `offset`, which ends the row, or takes it away if its equal is there: where it is. -/
def oneInRow (compactor offset : Address) : BaseIO Address := do
  let size := (← rowEnd compactor) - offset
  let place ← rowPlace compactor offset
  let hash := (← hashBytes place size 0).toAddress
  let ones ← fieldOf compactor onesField
  let row ← rowWhere (fun row => do
    if (← load (row.past rowValueAt)) != size then return false
    return (← compareBytes (← rowPlace compactor (← load row)) place size) == 1) ones offset hash
  let known ← load row
  if known == 0 then
    fillRow ones row offset size hash
    return offset
  store (fieldPlace compactor rowEndField) offset
  return known

/-- Remembers where the object went; one with a single owner is not met again. -/
def remember (compactor x offset : Address) : BaseIO UInt64 := do
  unless ← isExclusive x do
    let places ← fieldOf compactor placesField
    let hash ← Keys.places.hash x
    fillRow places (← rowIn .places places x hash) x offset hash
  pointerTo compactor offset

/-- Writes an object without fields. -/
def writeLeaf (compactor x tag : Address) : BaseIO UInt64 := do
  let offset ← rowEnd compactor
  let bytes ← longBytesOf x
  let place ← reserve compactor bytes
  if isTag tag .bigNumber then
    writeHeader place bytes 0 tag
    let count ← limbCount x
    let longCount := (count + 1) >>> 1
    store32 (place.past longLimbRoomAt) longCount.toUInt32
    store32 (place.past longLimbCountAt) (if ← isNegative x then 0 - longCount.toUInt32 else longCount.toUInt32)
    store64 (place.past longLimbsPlaceAt) (← pointerTo compactor (offset.past longLimbsAt))
    copy (place.past longLimbsAt) (limbsOf x) (limbRow count)
    return ← remember compactor x offset
  writeHeader place notSaid (← otherOf x) tag
  let isText := isTag tag .string
  let size ← load (x.past (if isText then textSizeAt else arraySizeAt))
  store (place.past longSizeAt) size
  store (place.past longCapacityAt) size
  if isText then
    store (place.past longTextLengthAt) (← textLength x)
    copy (place.past longTextBytesAt) (textBytes x) size
  else copy (place.past longValuesAt) (arrayValues x) (size * (← otherOf x))
  remember compactor x (← oneInRow compactor offset)

/-! ## Objects with fields

A frame stands for each object whose fields are being written: the frame of the object that asked for it, the object,
the field that comes next, the end of the fields, where the next word goes, and the fields' words. -/

@[inline] def parentAt : Nat := fieldsAt
@[inline] def objectAt : Nat := parentAt + wordBytes
@[inline] def nextFieldAt : Nat := objectAt + wordBytes
@[inline] def lastFieldAt : Nat := nextFieldAt + wordBytes
@[inline] def nextWordAt : Nat := lastFieldAt + wordBytes
@[inline] def wordsAt : Nat := byWidth 32 48

/-- A value that its object only has when it is asked for, now that it is there. -/
def settleValue (x tag : Address) : BaseIO Unit := do
  if isTag tag .thunk then
    keep x
    dropValue (← thunkGet x)
  if isTag tag .task then
    keep x
    dropValue (← taskGet x)

def newFrame (parent x tag : Address) : BaseIO Address := do
  settleValue x tag
  let count ← if isTag tag .thunk || isTag tag .task then pure 1 else fieldCount x tag
  let frame ← newRoom ((longWord count).past wordsAt)
  let start := x + fieldsStart tag
  store (frame.past parentAt) parent
  store (frame.past objectAt) x
  store (frame.past nextFieldAt) start
  store (frame.past lastFieldAt) (start + word count)
  store (frame.past nextWordAt) (frame.past wordsAt)
  return frame

@[inline] def giveWord (frame : Address) (value : UInt64) : BaseIO Unit := do
  let place ← load (frame.past nextWordAt)
  store64 place value
  store (frame.past nextWordAt) (place.past longBytes)
  store (frame.past nextFieldAt) ((← load (frame.past nextFieldAt)).past wordBytes)

/-- Writes the object of a frame whose words are all there. -/
def writeObject (compactor frame : Address) : BaseIO UInt64 := do
  let x ← load (frame.past objectAt)
  let tag ← tagOf x
  let words := frame.past wordsAt
  let wordBytes := (← load (frame.past nextWordAt)) - words
  let offset ← rowEnd compactor
  let bytes ← longBytesOf x
  let place ← reserve compactor bytes
  if isTag tag .array then
    writeHeader place notSaid 0 tag
    let size ← arraySize x
    store (place.past longSizeAt) size
    store (place.past longCapacityAt) size
    copy (place.past longValuesAt) words wordBytes
  else if isTag tag .closure then
    writeHeader place bytes 0 tag
    store (place.past longFunctionAt) (← load (x.past functionAt))
    store16 (place.past longArityAt) (← load16 (x.past arityAt))
    store16 (place.past longFixedAt) (← load16 (x.past fixedAt))
    copy (place.past longClosureValuesAt) words wordBytes
    let functions := fieldPlace compactor functionsField
    store functions (← arrayPush (← load functions) (small (offset.past longFunctionAt)))
  else
    let fields ← otherOf x
    writeHeader place bytes fields tag
    copy (place.past fieldsAt) words wordBytes
    if tag < Tag.closure.code.toAddress then
      copy ((place + wordBytes).past fieldsAt) ((x + word fields).past fieldsAt) (← scalarBytesOf x fields)
  -- what changes and what runs is what it is, whatever it says
  if isTag tag .closure || isTag tag .reference then remember compactor x offset
  else do remember compactor x (← oneInRow compactor offset)

/-! ## A value -/

/-- The word for a value that needs no more than itself: a small number, or what is written already. Zero for others. -/
def knownWord (compactor x : Address) : BaseIO UInt64 := do
  if isSmall x then return by_width (longSmall (lowerHalf (halfSigned x))) x
  if isTag (← tagOf x) .bigNumber then
    let word ← longWordOf x
    if word != 0 then return word
  let count ← load32 x
  if count == 1 then return 0
  let row ← rowIn .places (← fieldOf compactor placesField) x (← Keys.places.hash x)
  if (← load row) != 0 then return ← pointerTo compactor (← load (row.past rowValueAt))
  if count != lasting.toUInt32 then return 0
  acrossRegions .there (← fieldOf compactor mapsField) (← fieldOf compactor regionsField) (lowerHalf x)

partial def forgetFrames (frame : Address) : BaseIO Unit := do
  if frame == 0 then return
  let parent ← load (frame.past parentAt)
  release frame
  forgetFrames parent

/-- Writes what the frames ask for, but not the object of the outermost, which only holds the value: the word of that, or
zero if something is refused. -/
partial def writeFrames (compactor frame : Address) : BaseIO UInt64 := do
  let field ← load (frame.past nextFieldAt)
  if field == (← load (frame.past lastFieldAt)) then
    let parent ← load (frame.past parentAt)
    let value ← if parent == 0 then load64 (frame.past wordsAt) else writeObject compactor frame
    release frame
    if parent == 0 then return value
    giveWord parent value
    return ← writeFrames compactor parent
  let x ← load field
  let known ← knownWord compactor x
  if known != 0 then
    giveWord frame known
    return ← writeFrames compactor frame
  let tag ← tagOf x
  if isTag tag .scalarArray || isTag tag .string || isTag tag .bigNumber then
    giveWord frame (← writeLeaf compactor x tag)
    return ← writeFrames compactor frame
  let isFunction := isTag tag .closure && (← fieldOf compactor formField) == Form.plain.version
  if isFunction || isTag tag .handle then
    refuseObject compactor (if isFunction then .function else .handle)
    forgetFrames frame
    return 0
  writeFrames compactor (← newFrame frame x tag)

/-! ## A file -/

/-- The hash that a name holds behind its two fields, or that of the empty name. -/
def hashOfName (name : Address) : BaseIO UInt64 := if isSmall name then return 1723 else load64 (fieldPlace name 2)

/-- Where on the usual systems nothing else lies: below what the stacks and the libraries take. -/
@[inline] def basesEnd : UInt64 := 0x7f0000000000
@[inline] def baseOfName (name : Address) : BaseIO UInt64 :=
  return ((← hashOfName name) % basesEnd) >>> baseShift <<< baseShift

def writeText (place : Address) (text : String) : BaseIO Unit :=
  placed text fun text => do copy place (textBytes text) (← textSize text)

@[inline] def fileLeanVersionAt : Nat := 7
@[inline] def fileHashAt : Nat := 40

/-- Begins a file in the row, at a multiple of what the system maps at once. Its objects follow. -/
def beginFile (compactor : Address) (form : Form) : BaseIO Address := do
  let unit : Address := 1 <<< baseShift.toAddress
  discard <| reserve compactor (0 - (← rowEnd compactor) &&& (unit - 1))
  let offset ← rowEnd compactor
  let base ← pointerTo compactor offset
  let place ← reserve compactor form.objectsAt.toAddress
  store64 place fileMark
  store8 (place.past fileVersionAt) form.version
  writeText (place.past fileLeanVersionAt) shortVersion
  writeText (place.past fileHashAt) (releaseHash ())
  store64 (place.past fileBaseAt) base
  return offset

/-- What follows the objects of an extended file: where they have functions, and the program that these belong to. -/
def functionsOf (compactor start : Address) (mark : String) : BaseIO ByteArray := do
  let place := fieldPlace compactor functionsField
  let offsets : Array Nat ← valueNow (← load place)
  store place (← newArray 0 1)
  let listed := offsets.foldl (fun bytes offset => bytes ++ bytesOfNumber (offset - start.toNat).toUInt64 8)
    (bytesOfNumber offsets.size.toUInt64 4)
  if offsets.isEmpty then return listed ++ bytesOfNumber 0 4
  return listed ++ bytesOfNumber 1 4 ++ bytesOfNumber 0 8 ++ bytesOfNumber mark.utf8ByteSize.toUInt64 4 ++ mark.toUTF8

/-- Writes beside the place of the file and then puts it there, so that nobody sees half a file and none that is in use
changes. -/
def writeFile (path : String) (bytes size : Address) (more : ByteArray) : IO Unit := do
  let beside := s!"{path}.tmp.{← C.getpid}"
  let refuse (why : String) : IO Unit := throw (.userError s!"failed to write '{path}': {why}")
  try
    let file ← openFile beside .write
    try
      writeWhole file bytes size
      discard <| onBytes more fun bytes size => (writeWhole file bytes size.toAddress).toBaseIO
    finally discard <| C.close file.toUInt64
  catch _ =>
    discard <| (onPath beside C.unlink).toBaseIO
    refuse "failed to create file"
  if failed (← onBoth beside path C.rename) then refuse s!"{← lastError}"

@[export lean_compacted_region_save]
def saveRegion (path key data regions previous : Address) (allowsFunctions : Bool) : IO NonScalar := do
  let path : String ← borrowed path
  let form := if allowsFunctions then Form.extended else .plain
  let compactor ← if isSmall previous then newCompactor (← baseOfName key) regions form else do
    let compactor ← loadKept (fieldPlace previous 0)
    drop previous
    pure compactor
  let start ← beginFile compactor form
  keepValue data
  let values := fieldPlace compactor valuesField
  store values (← arrayPush (← load values) data)
  let holder ← newWith 0 data
  let root ← writeFrames compactor (← newFrame 0 holder 0)
  release holder
  if root == 0 then
    let refusal := if (← fieldOf compactor refusalField) == Refusal.function.ctorIdx.toAddress then Refusal.function else .handle
    drop compactor
    throw (.userError s!"failed to write '{path}': {refusal.text}")
  let place ← rowPlace compactor start
  store64 (place.past form.rootAt) root
  let size := (← rowEnd compactor) - start
  let more ← match form with
    | .plain => pure .empty
    | .extended =>
      store (place.past fileHeaderBytes) (size - form.rootAt.toAddress)
      functionsOf compactor (start.past form.rootAt) (← programMark)
  writeFile path place size more
  -- a later part is counted from after all of this one
  discard <| reserve compactor more.size.toAddress
  return ← valueNow compactor

end Runtime
