import wean.Runtime.Width

/-!
WebAssembly's instructions as declarations. `instruction name : A B → C := "words"` is the function that the words
compute (`Backend/Pattern.lean`), exported as `name`. The register `address` stands for that of an address.
-/

namespace Runtime

/-- A place in the memory; object pointers are places too. It has a type of its own bits, for `USize` has 64 with either
width. Sizes and places within an object are told in it as well; what has 32 bits with either width is a `UInt32`. -/
abbrev Address := by_width UInt32 UInt64

/-! The way between numbers and addresses, written alike for both widths: some of these do nothing. -/

@[inline] def _root_.Nat.toAddress (value : Nat) : Address := by_width value.toUInt32 value.toUInt64
@[inline] def _root_.UInt8.toAddress (value : UInt8) : Address := by_width value.toUInt32 value.toUInt64
@[inline] def _root_.UInt16.toAddress (value : UInt16) : Address := by_width value.toUInt32 value.toUInt64
@[inline] def _root_.UInt32.toAddress (value : UInt32) : Address := by_width value value.toUInt64
@[inline] def _root_.UInt64.toAddress (value : UInt64) : Address := by_width value.toUInt32 value
@[inline] def _root_.USize.toAddress (value : USize) : Address := by_width value.toUInt32 value.toUInt64
@[inline] def _root_.UInt32.toUInt32 (value : UInt32) : UInt32 := value
@[inline] def _root_.UInt64.toUInt64 (value : UInt64) : UInt64 := value

/-- The words for the width: `address.add` is `i32.add` or `i64.add`, and `address.to_i32` and `address.of_i32` lead from one
register to the other, if there are two. -/
def wordsForWidth (words : String) : String :=
  let register := match width with | .narrow => "i32" | .wide => "i64"
  let word : String → List String
    | "address.to_i32" => match width with | .narrow => [] | .wide => ["i32.wrap_i64"]
    | "address.of_i32" => match width with | .narrow => [] | .wide => ["i64.extend_i32_u"]
    | word => [if word.startsWith "address." then register ++ word.drop "address".length else word]
  " ".intercalate ((words.splitOn " ").flatMap word)

syntax (docComment)? "instruction " ident " : " ident* " → " term " := " str : command

macro_rules
  | `($[$comment:docComment]? instruction $name : $types* → $result := $words) => do
    let type ← types.foldrM (fun type rest => `($type → $rest)) result
    let words := Lean.Syntax.mkStrLit (wordsForWidth words.getString)
    `($[$comment:docComment]? @[extern wasm inline $words:str, export $name] opaque $name : $type)

instruction load : Address → BaseIO Address := "address.load"
instruction load8 : Address → BaseIO Address := "address.load8_u"
instruction load16 : Address → BaseIO Address := "address.load16_u"
instruction load32 : Address → BaseIO UInt32 := "i32.load"
instruction load64 : Address → BaseIO UInt64 := "i64.load"
instruction loadFloat : Address → BaseIO Float := "f64.load"
instruction loadFloat32 : Address → BaseIO Float32 := "f32.load"
instruction store : Address Address → BaseIO Unit := "address.store"
instruction store8 : Address Address → BaseIO Unit := "address.store8"
instruction store16 : Address Address → BaseIO Unit := "address.store16"
instruction store32 : Address UInt32 → BaseIO Unit := "i32.store"
instruction store64 : Address UInt64 → BaseIO Unit := "i64.store"
instruction storeFloat : Address Float → BaseIO Unit := "f64.store"
instruction storeFloat32 : Address Float32 → BaseIO Unit := "f32.store"
/-- `copy to from bytes`; the two may overlap. -/
instruction copy : Address Address Address → BaseIO Unit := "memory.copy"
/-- `fill to byte bytes` -/
instruction fill : Address UInt32 Address → BaseIO Unit := "memory.fill"
instruction memoryPages : → BaseIO Address := "memory.size"
/-- The pages there were, or `-1`. -/
instruction growMemory : Address → BaseIO Address := "memory.grow"
/-- How many functions the program's table has. -/
instruction tableSize : → BaseIO UInt32 := "table.size"
instruction heapStart : → BaseIO Address := "heap"
instruction trap : → BaseIO Address := "unreachable"
instruction leadingZeros : Address → Address := "address.clz"
instruction leadingZeros32 : UInt32 → UInt32 := "i32.clz"
/-- Calls the function at a place of the table, which takes the address of its arguments. -/
instruction callAt : Address UInt32 → BaseIO Address := "call_indirect 0"

end Runtime
