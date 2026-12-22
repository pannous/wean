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
  return valueAt x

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

abbrev Table (α : Type) := Std.HashMap Key α

/-- The result for `key`, computed once if its value is `shared`. -/
@[inline] def once {α : Type} (shared : Bool) (key : Key) (compute : StateM (Table α) α) : StateM (Table α) α := do
  if !shared then compute else
  if let some known := (← get)[key]? then return known
  let made ← compute
  modify (·.insert key made)
  return made

end Runtime.Terms
