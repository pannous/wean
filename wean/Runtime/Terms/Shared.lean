import wean.Runtime.Array
import Lean.Expr
import Std.Data.HashMap

/-!
What walks over terms needs: whether a part has more than one owner, and tables by the place of a part. A walk that
remembers the shared parts takes as long as the term has different parts, not as long as it is when written out.
-/

namespace Runtime.Terms
open Backend.Layout

/-- A value that its owner keeps. -/
@[inline] def lent {α : Type} [Nonempty α] (x : Address) : BaseIO α := do
  keepValue x
  valueNow x

/-- A call whose objects count as so many. -/
@[inline] def countedAs {α : Type} (worth : UInt64 → UInt64) (call : BaseIO α) : BaseIO α := do
  let before ← load64 heartbeatsAt.toAddress
  let made ← call
  store64 heartbeatsAt.toAddress (before + worth ((← load64 heartbeatsAt.toAddress) - before))
  return made

/-- What is made to find the answer is not counted as work of who asks: Lean's own runtime makes no such objects, and a
limit is to end the same programs. The call must be of a function that is not inlined, else parts of it may be moved to
where the answer is used. -/
@[inline] def uncountedCall {α : Type} (call : BaseIO α) : BaseIO α := countedAs (fun _ => 0) call

@[noinline] def uncounted {α : Type} (answer : Unit → BaseIO α) : BaseIO α := uncountedCall (answer ())

/-- Whether an object has more than one owner, or lasts. -/
@[extern wasm inline "#1 i32.load i32.const 1 i32.ne"] opaque isShared {α : Type} (value : @& α) : Bool

@[extern wasm inline "#1"] opaque placeOf {α : Type} (value : @& α) : Address
@[inline] def samePlace {α : Type} (a b : @& α) : Bool := placeOf a == placeOf b

/-- The place of a value with a number: a depth of binders, or the place of a second value, each in 32 bits. -/
structure Key where
  bits : UInt64
  deriving BEq

/-- Objects lie at multiples of 8, and a `shortPlace` counts them where addresses are wide. -/
instance : Hashable Key := ⟨fun key => key.bits >>> by_width 3 0 ^^^ key.bits >>> 32⟩

@[inline] def keyOf {α : Type} (value : @& α) (other : UInt32 := 0) : Key :=
  ⟨other.toUInt64 <<< 32 ||| (shortPlace (placeOf value)).toUInt64⟩

abbrev Table (α : Type) := Std.HashMap Key α

/-! ## A walk's own table

Asked at nearly every part of every term, so it lies flat in memory and is changed in place: rows with a key and the
place of its value, empty while the key is zero. An array owns the values. There are no rows before the first is filled. -/

structure Seen (α : Type) where
  rows : ByteArray
  values : Array α
  count : UInt32
  lastRow : UInt32

instance {α : Type} : Nonempty (Seen α) := ⟨⟨.empty, #[], 0, 0⟩⟩

@[inline] def rowsAt : Nat := fieldsAt
@[inline] def valuesAt : Nat := rowsAt + wordBytes
@[inline] def countAt : Nat := valuesAt + wordBytes
@[inline] def lastRowAt : Nat := countAt + 4

@[inline] def rowShift : Address := 4
@[inline] def rowValueAt : Nat := 8
@[inline] def firstRows : Address := 16

@[noinline] private def Seen.make : BaseIO Address := do
  let seen ← newConstructor 0 2 8
  store (seen.past rowsAt) nothing
  store (seen.past valuesAt) nothing
  store32 (seen.past countAt) 0
  store32 (seen.past lastRowAt) 0
  return seen

/-- 2^64 divided by the golden ratio: the upper half of the product depends on all bits of the key. -/
@[inline] def spreading : UInt64 := 0x9e3779b97f4a7c15

/-- The row of a key, or the empty one where it belongs. -/
partial def rowFrom (rows last index : Address) (key : UInt64) : BaseIO Address := do
  let row := (rows + (index &&& last) <<< rowShift).past fieldsAt
  let known ← load64 row
  if known == key || known == 0 then return row
  rowFrom rows last (index + 1) key

@[inline] def rowIn (rows last : Address) (key : UInt64) : BaseIO Address :=
  rowFrom rows last (key * spreading >>> 32).toAddress key

partial def moveRows (row stop rows last : Address) : BaseIO Unit := do
  if row == stop then return
  let key ← load64 row
  if key != 0 then
    let moved ← rowIn rows last key
    store64 moved key
    store (moved.past rowValueAt) (← load (row.past rowValueAt))
  moveRows (row + 1 <<< rowShift) stop rows last

/-- Twice the rows, or the first ones. -/
@[noinline] private def Seen.widen (seen : Address) : BaseIO Unit := do
  let last := (← load32 (seen.past lastRowAt)).toAddress
  let before ← load (seen.past rowsAt)
  let size := if last == 0 then firstRows else (last + 1) <<< 1
  let bytes := size <<< rowShift
  let rows ← newRoom (bytes.past fieldsAt)
  fill (rows.past fieldsAt) 0 bytes
  store (seen.past rowsAt) rows
  store32 (seen.past lastRowAt) (size - 1).toUInt32
  if last == 0 then return
  let start := before.past fieldsAt
  moveRows start (start + (last + 1) <<< rowShift) rows (size - 1)
  release before

/-- The row for a key in a table that has room for one more. -/
@[inline] private def Seen.rowFor (seen : Address) (key : Key) : BaseIO Address := do
  if (← load32 (seen.past countAt)) <<< 1 >= (← load32 (seen.past lastRowAt)) then uncountedCall (Seen.widen seen)
  rowIn (← load (seen.past rowsAt)) (← load32 (seen.past lastRowAt)).toAddress key.bits

@[inline] private def Seen.enter (seen row : Address) (key : Key) : BaseIO Unit := do
  store64 row key.bits
  store32 (seen.past countAt) ((← load32 (seen.past countAt)) + 1)

private def Seen.wasPlaceHere (seen : Address) (key : Key) : BaseIO Bool := do
  let row ← rowFor seen key
  if (← load64 row) == key.bits then return true
  enter seen row key
  return false

@[noinline] private def Seen.own (seen value : Address) : BaseIO Unit := do
  let values ← load (seen.past valuesAt)
  store (seen.past valuesAt) (← arrayPush (← if isSmall values then newArray 0 firstRows else pure values) value)

private def Seen.addPlace (seen : Address) (key : Key) (value : Address) : BaseIO Unit := do
  let row ← rowFor seen key
  enter seen row key
  store (row.past rowValueAt) value
  uncountedCall (own seen value)

/-- The place of the value that was added for a key, or zero. -/
private def Seen.placeFor (seen : Address) (key : Key) : BaseIO Address := do
  let last := (← load32 (seen.past lastRowAt)).toAddress
  if last == 0 then return 0
  let row ← rowIn (← load (seen.past rowsAt)) last key.bits
  if (← load64 row) == 0 then return 0 else load (row.past rowValueAt)

@[inline] def Seen.new (α : Type) : BaseIO (Seen α) := do valueNow (← uncountedCall Seen.make)
/-- Whether the walk was here before; from now on it was. -/
@[inline] def Seen.wasHere (seen : @& Seen Unit) (key : Key) : BaseIO Bool := wasPlaceHere (placeOf seen) key

@[inline] def Seen.find? {α : Type} [Nonempty α] (seen : @& Seen α) (key : Key) : BaseIO (Option α) := do
  let known ← placeFor (placeOf seen) key
  if known == 0 then return none
  return some (← lent known)

/-- The result for `key`, computed once if its value is `shared`. -/
@[inline] def Seen.once {α : Type} [Nonempty α] (seen : @& Seen α) (shared : Bool) (key : Key) (compute : BaseIO α) :
    BaseIO α := do
  if !shared then return ← compute
  let known ← placeFor (placeOf seen) key
  if known != 0 then return ← lent known
  let made ← compute
  addPlace (placeOf seen) key (addressOf made)
  return made

end Runtime.Terms
