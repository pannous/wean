import wean.Runtime.Width

/-!
WebAssembly's instructions as declarations. `instruction name : A B → C := "words"` is the function that the words
compute (`Backend/Pattern.lean`), exported as `name`.
-/

namespace Runtime

/-- A place in the memory; object pointers are places too. It has a type of its own bits, for `USize` has 64. -/
abbrev Address := UInt32

syntax (docComment)? "instruction " ident " : " ident* " → " term " := " str : command

macro_rules
  | `($[$comment:docComment]? instruction $name : $types* → $result := $words) => do
    let type ← types.foldrM (fun type rest => `($type → $rest)) result
    `($[$comment:docComment]? @[extern wasm inline $words:str, export $name] opaque $name : $type)

instruction load : Address → BaseIO Address := "i32.load"
instruction load8 : Address → BaseIO Address := "i32.load8_u"
instruction load16 : Address → BaseIO Address := "i32.load16_u"
instruction load64 : Address → BaseIO UInt64 := "i64.load"
instruction loadFloat : Address → BaseIO Float := "f64.load"
instruction loadFloat32 : Address → BaseIO Float32 := "f32.load"
instruction store : Address Address → BaseIO Unit := "i32.store"
instruction store8 : Address Address → BaseIO Unit := "i32.store8"
instruction store16 : Address Address → BaseIO Unit := "i32.store16"
instruction store64 : Address UInt64 → BaseIO Unit := "i64.store"
instruction storeFloat : Address Float → BaseIO Unit := "f64.store"
instruction storeFloat32 : Address Float32 → BaseIO Unit := "f32.store"
/-- `copy to from bytes`; the two may overlap. -/
instruction copy : Address Address Address → BaseIO Unit := "memory.copy"
/-- `fill to byte bytes` -/
instruction fill : Address Address Address → BaseIO Unit := "memory.fill"
instruction memoryPages : → BaseIO Address := "memory.size"
/-- The pages there were, or `-1`. -/
instruction growMemory : Address → BaseIO Address := "memory.grow"
/-- How many functions the program's table has. -/
instruction tableSize : → BaseIO Address := "table.size"
instruction heapStart : → BaseIO Address := "heap"
instruction trap : → BaseIO Address := "unreachable"
instruction leadingZeros : Address → Address := "i32.clz"
/-- Calls the function at a place of the table, which takes the address of its arguments. -/
instruction callAt : Address Address → BaseIO Address := "call_indirect 0"

end Runtime
