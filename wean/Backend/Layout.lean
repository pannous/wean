/-!
How objects lie in memory on wasm32, as in `lean.h` with words of 4 bytes. The emitter and the runtime share this file.
A pointer whose last bit is set is a small number in its other 31 bits. The language's own word, `USize`, has 64 bits as in
Lean's module files, whatever an address takes.
-/

namespace Backend.Layout

@[inline] def wordBytes : Nat := 4
@[inline] def usizeBytes : Nat := 8

/-! The header: the count, the bytes it asked for if they can be said there, one byte for the kind's own use, and the tag. -/
@[inline] def countAt : Nat := 0
@[inline] def sizeAt : Nat := 4
@[inline] def otherAt : Nat := 6
@[inline] def tagAt : Nat := 7
/-- Where the fields begin. -/
@[inline] def fieldsAt : Nat := 8

/-- The word behind the count. -/
@[inline] def header (said other tag : UInt32) : UInt32 := said ||| other <<< 16 ||| tag <<< 24
/-- The largest object whose memory comes from the list of its size. -/
@[inline] def mostSmall : Nat := 512

/-- The count of an object that lasts for the whole run. -/
@[inline] def lasting : Nat := 0

inductive Tag where
  | closure | array | structArray | scalarArray | string | bigNumber | thunk | task | reference | handle | promise
  deriving BEq

/-- Constructors have the tags below. -/
@[inline] def Tag.code : Tag → Nat
  | .closure => 245
  | .array => 246
  | .structArray => 247
  | .scalarArray => 248
  | .string => 249
  | .bigNumber => 250
  | .thunk => 251
  | .task => 252
  | .reference => 253
  | .handle => 254
  | .promise => 255

/-! A closure: its function's place in the table, how many arguments that takes, how many are here, and these. -/
@[inline] def functionAt : Nat := 8
@[inline] def arityAt : Nat := 12
@[inline] def fixedAt : Nat := 14
@[inline] def closureValuesAt : Nat := 16

/-! A text: its bytes with the closing zero, the bytes there is room for, its characters, and the bytes. -/
@[inline] def textSizeAt : Nat := 8
@[inline] def textCapacityAt : Nat := 12
@[inline] def textLengthAt : Nat := 16
@[inline] def textBytesAt : Nat := 20

/-! A big number: the sign in `other`, how many limbs of 32 bits, and these, the lowest first. -/
@[inline] def limbCountAt : Nat := 8
@[inline] def limbsAt : Nat := 12
@[inline] def limbBits : Nat := 32

/-- Small natural numbers are below: those of 31 bits that are no negative integer's, so that a small number means the
same as either. -/
@[inline] def smallLimit : Nat := 0x40000000

/-- The hash for what a module has under a name. -/
def keyIn (module name : Lean.Name) : UInt64 := mixHash (hash module) (hash name)

/-! The low memory: the landmarks, the runtime's own words, the arguments of a closure's call with room before them for those the
closure holds, and the static data. -/
/-- What is known when all of the program is written. The start puts it here, where the runtime finds it: what a library has is
written before the program on it. -/
inductive Landmark where
  /-- Where static data ends and the heap begins. -/
  | heap
  /-- The functions and constants that can be asked for by name, and the modules with their initializers, as
  `Emit.lean` writes them. -/
  | functions | modules
  /-- Of the bytes of the program, so that two made apart have two. -/
  | stamp
  deriving Inhabited
def landmarks : List Landmark := [.heap, .functions, .modules, .stamp]
@[inline] def Landmark.address (landmark : Landmark) : Nat := (1 + landmark.ctorIdx) * wordBytes

/-! A table of what can be asked for by name: how many rows, the table below it, where the search goes on, or 0, what is added to the
places in its rows, and the rows: a hash and its place in the table of functions. The library's functions are known by their names, all
others by their module too: only what is imported from there is meant, no file's own definition. -/
@[inline] def rowCountAt : Nat := 0
@[inline] def tableBelowAt : Nat := 4
@[inline] def placesFromAt : Nat := 8
@[inline] def rowsAt : Nat := 12

@[inline] def runtimeAt : Nat := 24
@[inline] def argumentsAt : Nat := 2064
@[inline] def dataAt : Nat := 4096
@[inline] def mostArguments : Nat := (dataAt - argumentsAt) / wordBytes

end Backend.Layout
