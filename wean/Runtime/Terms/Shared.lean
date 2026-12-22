import Runtime.Array
import Runtime.Low
import Lean.Expr
import Std.Data.HashMap

/-!
What walks over terms needs: whether a part has more than one owner, and tables by the place of a part. A walk that
remembers the shared parts takes as long as the term has different parts, not as long as it is when written out.
-/

namespace Runtime.Terms

/-- A value that its owner keeps. -/
@[inline] def lent {α : Type} [Nonempty α] (x : Address) : BaseIO α := do
  keepValue x
  valueNow x

/-- What is made to find the answer is not counted as work of who asks: Lean's own runtime makes no such objects, and a
limit is to end the same programs. The call must be of a function that is not inlined, else parts of it may be moved to
where the answer is used. -/
@[inline] def uncountedCall {α : Type} (call : BaseIO α) : BaseIO α := do
  let before ← load64 heartbeatsAt.toUSize
  let made ← call
  store64 heartbeatsAt.toUSize before
  return made

@[noinline] def uncounted {α : Type} (answer : Unit → BaseIO α) : BaseIO α := uncountedCall (answer ())

/-- Whether an object has more than one owner, or lasts. -/
@[extern wasm inline "#1 i32.load i32.const 1 i32.ne"] opaque isShared {α : Type} (value : @& α) : Bool

@[extern wasm inline "#1"] opaque placeOf {α : Type} (value : @& α) : Address
@[inline] def samePlace {α : Type} (a b : @& α) : Bool := placeOf a == placeOf b

/-- The place of a value with a number: a depth of binders, or the place of a second value. -/
structure Key where
  bits : UInt64
  deriving BEq

/-- Objects lie at multiples of 8. -/
instance : Hashable Key := ⟨fun key => key.bits >>> 3 ^^^ key.bits >>> 32⟩

@[inline] def keyOf {α : Type} (value : @& α) (other : UInt32 := 0) : Key :=
  ⟨other.toUInt64 <<< 32 ||| (placeOf value).toUInt64⟩

/-! ## Tables

A row of slots, each a key and a number for it. No key is 0, for no value lies at the start of the memory: 0 is an empty
slot. The whole is one object, however many keys it has. -/

def slotBytes : Address := 16
def slotNumberAt : Address := 8
def firstSlots : Address := 16
/-- The slots are at least this many times the keys. -/
def slotsPerKey : Address := 2
/-- 2^64 divided by the golden ratio: it spreads places that lie side by side. -/
def spreading : UInt64 := 0x9e3779b97f4a7c15

/-- The slot that has the key, or the empty one where it belongs. -/
partial def slotFrom (slots last slot : Address) (key : UInt64) : BaseIO Address := do
  let place := slots + slot * slotBytes
  let held ← load64 place
  if held == key || held == 0 then return place
  slotFrom slots last ((slot + 1) &&& last) key

@[inline] def slotOf (slots count : Address) (key : UInt64) : BaseIO Address :=
  slotFrom slots (count - 1) ((key * spreading >>> 32).toUSize &&& (count - 1)) key

/-- The number of a key, 0 if it has none. -/
@[noinline] def numberOf (row : @& ByteArray) (key : Key) : UInt32 := answerOf do
  let row := placeOf row
  let bytes ← arraySize row
  if bytes == 0 then return 0
  return (← load ((← slotOf (arrayValues row) (bytes / slotBytes) key.bits) + slotNumberAt)).toUInt32

partial def takeSlots (from_ stop slots count : Address) : BaseIO Unit := do
  if from_ == stop then return
  let key ← load64 from_
  if key != 0 then
    let place ← slotOf slots count key
    store64 place key
    store (place + slotNumberAt) (← load (from_ + slotNumberAt))
  takeSlots (from_ + slotBytes) stop slots count

/-- The row with a key that it does not have yet, whose number is how many keys there are now. -/
@[noinline] def withKey (row : ByteArray) (key : Key) (number : UInt32) : ByteArray := answerOf do
  let mut row := addressOf row
  let count := (← arraySize row) / slotBytes
  if number.toUSize * slotsPerKey > count then
    let wider := if count == 0 then firstSlots else count * 2
    let made ← newBytes (wider * slotBytes) (wider * slotBytes)
    fill (arrayValues made) 0 (wider * slotBytes)
    takeSlots (arrayValues row) (arrayValues row + count * slotBytes) (arrayValues made) wider
    drop row
    row := made
  else row ← ownBytes row
  let place ← slotOf (arrayValues row) ((← arraySize row) / slotBytes) key.bits
  store64 place key.bits
  store (place + slotNumberAt) number.toUSize
  valueNow row

/-- Values by their keys: the number of a key is the place of its value, counted from 1. -/
structure Table (α : Type) where
  row : ByteArray := .empty
  values : Array α := #[]

instance {α : Type} : Nonempty (Table α) := ⟨{}⟩

@[noinline] def Table.find? {α : Type} (table : @& Table α) (key : Key) : Option α :=
  match numberOf table.row key with
  | 0 => none
  | number => table.values[number.toNat - 1]?

@[noinline] def Table.insert {α : Type} (table : Table α) (key : Key) (value : α) : Table α :=
  match numberOf table.row key with
  | 0 =>
    let { row, values } := table
    let values := values.push value
    { row := withKey row key values.size.toUInt32, values }
  | number => { table with values := table.values.setIfInBounds (number.toNat - 1) value }

/-! A walk's own table, whose rows are not counted as work. -/

abbrev Seen (α : Type) := IO.Ref (Table α)

@[noinline] private def Seen.make (α : Type) : BaseIO (Seen α) := IO.mkRef {}
@[noinline] private def Seen.look {α : Type} (seen : @& Seen α) (key : Key) : BaseIO (Option α) := return (← seen.get).find? key
@[noinline] private def Seen.put {α : Type} (seen : @& Seen α) (key : Key) (value : α) : BaseIO Unit :=
  seen.modify (·.insert key value)
@[noinline] private def Seen.enter (seen : @& Seen Unit) (key : Key) : BaseIO Bool :=
  seen.modifyGet fun table => if numberOf table.row key == 0 then (false, table.insert key ()) else (true, table)

@[inline] def Seen.new (α : Type) : BaseIO (Seen α) := uncountedCall (Seen.make α)
@[inline] def Seen.find? {α : Type} (seen : @& Seen α) (key : Key) : BaseIO (Option α) := uncountedCall (seen.look key)
@[inline] def Seen.add {α : Type} (seen : @& Seen α) (key : Key) (value : α) : BaseIO Unit := uncountedCall (seen.put key value)
/-- Whether the walk was here before; from now on it was. -/
@[inline] def Seen.wasHere (seen : @& Seen Unit) (key : Key) : BaseIO Bool := uncountedCall (seen.enter key)

/-- The result for `key`, computed once if its value is `shared`. -/
@[inline] def Seen.once {α : Type} (seen : @& Seen α) (shared : Bool) (key : Key) (compute : BaseIO α) : BaseIO α := do
  if !shared then return ← compute
  if let some known ← seen.find? key then return known
  let made ← compute
  seen.add key made
  return made

end Runtime.Terms
