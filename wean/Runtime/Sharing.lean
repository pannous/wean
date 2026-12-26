import wean.Runtime.Array

/-!
Equal objects as one (lean/src/runtime/sharecommon.cpp): a value is built anew from its parts up, and of what is built
only the first of equal objects stays. As the parts are one already, two objects are equal if their bytes are.
-/

namespace Runtime
open Backend.Layout

/-! ## Objects as bytes -/

/-- Constructors, arrays, texts and big numbers are made one; what runs or changes stays what it is. -/
@[inline] def isShareable (tag : Address) : Bool :=
  tag < Tag.closure.code.toAddress || isTag tag .array || isTag tag .scalarArray || isTag tag .string || isTag tag .bigNumber

/-- What an object says in its header beside its tag: its kind's byte, or for a number whose sign stands elsewhere whether it is
negative. -/
@[inline] def besideTag : Address → Address → BaseIO Address :=
  by_width (fun x _ => otherOf x) (fun x tag => do
    if !isTag tag .bigNumber then return ← otherOf x
    return if isBelowZero (← load32 (x.past limbCountAt)) then 1 else 0)

/-- What an object says beside that: where it begins, and its bytes. -/
def bodyOf (x tag : Address) : BaseIO (Address × Address) := do
  if isTag tag .array then return (arrayValues x, word (← arraySize x))
  if isTag tag .scalarArray then return (arrayValues x, (← arraySize x) * (← otherOf x))
  if isTag tag .string then return (textBytes x, ← textSize x)
  if isTag tag .bigNumber then return (limbsOf x, limbRow (← limbCount x))
  return (x.past fieldsAt, (← saidBytes x) - fieldsAt.toAddress)

@[export lean_sharecommon_eq]
def sameObject (a b : Address) : BaseIO Bool := do
  if a == b then return true
  let tag ← tagOf a
  if tag != (← tagOf b) || (← besideTag a tag) != (← besideTag b tag) then return false
  let ((start, size), (start', size')) := (← bodyOf a tag, ← bodyOf b tag)
  if size != size' then return false
  return (← compareBytes start start' size) == 1

@[export lean_sharecommon_hash]
def objectHash (x : Address) : BaseIO UInt64 := do
  let tag ← tagOf x
  let (start, size) ← bodyOf x tag
  hashBytes start size (tag <<< 8 ||| (← besideTag x tag)).toUInt64

/-! ## Building anew -/

/-- What is built from other objects; the rest are bytes and stay the object they are, if they are the first. -/
@[inline] def hasParts (tag : Address) : Bool := tag < Tag.closure.code.toAddress || isTag tag .array

/-- A new object like `x`, whose fields are still to be written. -/
def emptied (x tag : Address) : BaseIO Address := do
  if isTag tag .array then
    let size ← arraySize x
    newArray size size
  else
    let fields ← otherOf x
    let (start, size) ← bodyOf x tag
    let made ← newConstructor tag fields (size - word fields)
    let numbers := fieldsAt.toAddress + word fields
    copy (made + numbers) (x + numbers) (start + size - (x + numbers))
    return made

/-- The fields of an object with parts: where they begin and where they end. -/
@[inline] def fieldsOf (x tag : Address) : BaseIO (Address × Address) := do
  let start := x + fieldsStart tag
  return (start, start + word (← fieldCount x tag))

/-! ## Tables

Objects by their place or by what they say. A table is a constructor that holds its rows, their count and the last one;
a row has its key, its value and the key's hash, a word each, and is empty while the key is zero. -/

inductive Keys where
  | places | bodies

@[inline] def rowShift : Address := by_width 4 5
@[inline] def firstRows : Address := 64
@[inline] def rowValueAt : Nat := wordBytes
@[inline] def rowHashAt : Nat := 2 * wordBytes
@[inline] def rowsAt : Nat := fieldsAt
@[inline] def tableCountAt : Nat := fieldsAt + wordBytes
@[inline] def lastRowAt : Nat := fieldsAt + 2 * wordBytes

def setRows (table count : Address) : BaseIO Unit := do
  let bytes := count <<< rowShift
  let rows ← newRoom (bytes.past fieldsAt)
  fill (rows.past fieldsAt) 0 bytes
  store (table.past rowsAt) rows
  store (table.past lastRowAt) (count - 1)

def newTable : BaseIO Address := do
  let table ← newConstructor 0 1 (word 2)
  store (table.past tableCountAt) 0
  setRows table firstRows
  return table

@[inline] def Keys.hash (keys : Keys) (x : Address) : BaseIO Address :=
  match keys with
  | .places => return (x >>> 3) * (0x9e3779b1 : Address) >>> 7
  | .bodies => return (← objectHash x).toAddress

/-- The key's row, or the empty one where it is to stand. `isSame` says of a row with another key and the same hash
whether it is the one. -/
@[specialize] partial def findRow (isSame : Address → BaseIO Bool) (rows last index key hash : Address) : BaseIO Address := do
  let row := (rows + (index &&& last) <<< rowShift).past fieldsAt
  let known ← load row
  if known == 0 || known == key then return row
  if (← load (row.past rowHashAt)) == hash then
    if ← isSame row then return row
  findRow isSame rows last (index + 1) key hash

@[inline] def rowWhere (isSame : Address → BaseIO Bool) (table key hash : Address) : BaseIO Address := do
  findRow isSame (← load (table.past rowsAt)) (← load (table.past lastRowAt)) hash key hash

@[inline] def rowIn (keys : Keys) (table key hash : Address) : BaseIO Address :=
  match keys with
  | .places => rowWhere (fun _ => return false) table key hash
  | .bodies => rowWhere (fun row => do sameObject (← load row) key) table key hash

def writeRow (row key value hash : Address) : BaseIO Unit := do
  store row key
  store (row.past rowValueAt) value
  store (row.past rowHashAt) hash

/-- Every key stands once, so that a place is enough to find the row for it. -/
partial def moveRows (row stop table : Address) : BaseIO Unit := do
  if row == stop then return
  let key ← load row
  if key != 0 then
    let hash ← load (row.past rowHashAt)
    writeRow (← rowIn .places table key hash) key (← load (row.past rowValueAt)) hash
  moveRows (row + 1 <<< rowShift) stop table

/-- Fills an empty row. At most half of the rows are filled. -/
def fillRow (table row key value hash : Address) : BaseIO Unit := do
  writeRow row key value hash
  let count := (← load (table.past tableCountAt)) + 1
  store (table.past tableCountAt) count
  let size := (← load (table.past lastRowAt)) + 1
  if count <= size >>> 1 then return
  let rows ← load (table.past rowsAt)
  setRows table (size <<< 1)
  moveRows (rows.past fieldsAt) ((rows + size <<< rowShift).past fieldsAt) table
  release rows

/-! ## In one walk

The tables take no hold of what is in them: the value outlasts the walk, and what is new belongs to the result. -/

/-- The object that stands for all equal to `made`, for a new owner. Takes `made`. -/
def theOne (made ones : Address) : BaseIO Address := do
  let hash ← Keys.bodies.hash made
  let row ← rowIn .bodies ones made hash
  let one ← load row
  if one == 0 then
    fillRow ones row made made hash
    return made
  keep one
  drop made
  return one

mutual
/-- `known`: what was made of the objects that have several owners. -/
partial def shareWalk (x known ones : Address) : BaseIO Address := do
  if isSmall x then return x
  let tag ← tagOf x
  if !hasParts tag then
    keep x
    return ← if isShareable tag then theOne x ones else pure x
  if ← isExclusive x then return ← theOne (← shareParts x tag known ones) ones
  let hash ← Keys.places.hash x
  let made ← load ((← rowIn .places known x hash).past rowValueAt)
  if made != 0 then
    keep made
    return made
  let made ← theOne (← shareParts x tag known ones) ones
  -- the walk through the parts may have moved the rows
  fillRow known (← rowIn .places known x hash) x made hash
  return made

partial def shareParts (x tag known ones : Address) : BaseIO Address := do
  let made ← emptied x tag
  let (start, stop) ← fieldsOf x tag
  shareFields start stop (made + fieldsStart tag) known ones
  return made

partial def shareFields (field stop to known ones : Address) : BaseIO Unit := do
  if field == stop then return
  store to (← shareWalk (← load field) known ones)
  shareFields (field.past wordBytes) stop (to.past wordBytes) known ones
end

@[export lean_sharecommon_quick]
def shareQuick (x : Address) : BaseIO Address := do
  let (known, ones) := (← newTable, ← newTable)
  let made ← shareWalk x known ones
  drop known
  drop ones
  return made

/-! ## With tables of the program

The state is a pair of what was made of each object, and of the objects that stand for their equals; the program says
how these are searched and filled. The objects still to be built wait in a list, so that a deep value needs no deep stack. -/

/-- The program's functions, in the order of `ShareCommon.StateFactoryImpl`, where they follow the empty state. -/
inductive TableStep where
  | findMade | addMade | findOne | addOne

@[inline] def TableStep.function (step : TableStep) (factory : Address) : BaseIO Address := do
  loadKept <| fieldPlace factory <| match step with
    | .findMade => 1
    | .addMade => 2
    | .findOne => 3
    | .addOne => 4

@[inline] def madeTable : Address := 0
@[inline] def onesTable : Address := 1

/-- What is found for the key, which the table owns; zero if nothing is. -/
def foundIn (table step key : Address) : BaseIO Address := do
  keepValue table
  keep key
  let found ← applyTwo step table key
  if isSmall found then return 0
  let value ← fieldOf found 0
  dropValue found
  return value

def madeOf (factory state x : Address) : BaseIO Address := do
  foundIn (← fieldOf state madeTable) (← TableStep.findMade.function factory) x

/-- Takes a table out of the state, so that it has one owner while it changes. -/
@[inline] def changeTable (state table : Address) (change : Address → BaseIO Address) : BaseIO Unit := do
  let place := fieldPlace state table
  let before ← load place
  store place nothing
  store place (← change before)

/-- Takes `x` and `made`. -/
def addMade (factory state x made : Address) : BaseIO Unit := do
  let step ← TableStep.addMade.function factory
  changeTable state madeTable fun table => do
    store (argumentsAt.toAddress.past (2 * wordBytes)) made
    store (argumentsAt.toAddress.past wordBytes) x
    store argumentsAt.toAddress table
    apply step 3

/-- Remembers the object that stands for `x`, which is `made` if nothing equal was there before. Takes `made`. -/
def settle (factory state x made : Address) : BaseIO Unit := do
  let one ← foundIn (← fieldOf state onesTable) (← TableStep.findOne.function factory) made
  keep x
  if one != 0 then
    keep one
    drop made
    return ← addMade factory state x one
  keepMany made 3
  let step ← TableStep.addOne.function factory
  changeTable state onesTable fun table => applyTwo step table made
  addMade factory state x made
  addMade factory state made made

/-- Writes what stands for each field, and puts the fields for which nothing does yet before `waiting`. -/
partial def gatherParts (factory state field stop to waiting : Address) : BaseIO Address := do
  if field == stop then return waiting
  let x ← load field
  let staysItself ← if isSmall x then pure true else do pure <| !isShareable (← tagOf x)
  let one ← if staysItself then pure x else madeOf factory state x
  let waiting ← if one == 0 then newPair 0 x waiting else pure waiting
  store to one
  gatherParts factory state (field.past wordBytes) stop (to.past wordBytes) waiting

/-- Builds the first of the objects that wait, once its parts are built. -/
partial def shareWaiting (factory state waiting : Address) : BaseIO Unit := do
  if waiting == 0 then return
  let x ← fieldOf waiting 0
  let tag ← tagOf x
  let ready (made : Address) : BaseIO Unit := do
    let next ← fieldOf waiting 1
    release waiting
    settle factory state x made
    shareWaiting factory state next
  if !hasParts tag then
    keep x
    return ← ready x
  let made ← emptied x tag
  let (start, stop) ← fieldsOf x tag
  let to := made + fieldsStart tag
  let more ← gatherParts factory state start stop to waiting
  if more == waiting then
    keepFrom to (to + (stop - start))
    ready made
  else
    release made
    shareWaiting factory state more

@[export lean_state_sharecommon]
def shareIn (factory before x : Address) : BaseIO Address := do
  if isSmall x then return ← newPair 0 x before
  if !isShareable (← tagOf x) then return ← newPair 0 x before
  let state ← newPair 0 (← loadKept (fieldPlace before madeTable)) (← loadKept (fieldPlace before onesTable))
  dropValue before
  if (← madeOf factory state x) == 0 then shareWaiting factory state (← newPair 0 x 0)
  let one ← madeOf factory state x
  keep one
  drop x
  newPair 0 one state

end Runtime
