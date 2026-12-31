/-!
WebAssembly's binary format: modules as data, and their bytes.
-/

namespace Backend.Wasm

inductive ValueType where
  | i32 | i64 | f32 | f64
  deriving BEq, Hashable, Inhabited, Repr

def ValueType.code : ValueType → UInt8
  | .i32 => 0x7f
  | .i64 => 0x7e
  | .f32 => 0x7d
  | .f64 => 0x7c

/-- As the text format has it. -/
def ValueType.name : ValueType → String
  | .i32 => "i32"
  | .i64 => "i64"
  | .f32 => "f32"
  | .f64 => "f64"

structure FunctionType where
  params : Array ValueType
  results : Array ValueType
  deriving BEq, Hashable, Inhabited, Repr

/-- What a block leaves on the stack. -/
abbrev BlockType := Option ValueType

/-- Functions and types are named by their index, labels by their distance. A plain instruction is one without
an operand, given by its bytes. -/
inductive Instruction where
  | plain (code : Array UInt8)
  | memory (code : UInt8) (align offset : Nat)
  | constI32 (value : UInt32)
  | constI64 (value : UInt64)
  | constF32 (bits : UInt32)
  | constF64 (bits : UInt64)
  /-- A number of this type that the module is given when it is loaded (`Module.given`), so much further on. -/
  | past (type : ValueType) (given offset : Nat)
  | localGet (index : Nat)
  | localSet (index : Nat)
  | localTee (index : Nat)
  | call (function : Nat)
  | returnCall (function : Nat)
  | callIndirect (type : Nat)
  | returnCallIndirect (type : Nat)
  | block (type : BlockType) (body : Array Instruction)
  | loop (type : BlockType) (body : Array Instruction)
  | branchIf (type : BlockType) (yes no : Array Instruction)
  | jump (label : Nat)
  | jumpIf (label : Nat)
  | jumpTable (labels : Array Nat) (otherwise : Nat)
  deriving Inhabited

abbrev Code := Array Instruction

/-- A whole number as a constant of a type. -/
def ValueType.number (type : ValueType) (value : Nat) : Instruction :=
  match type with
  | .i32 => .constI32 value.toUInt32
  | .i64 => .constI64 value.toUInt64
  | .f32 => .constF32 (Float32.ofNat value).toBits
  | .f64 => .constF64 (Float.ofNat value).toBits

/-- What another module has under a name. -/
structure Symbol where
  module : String
  name : String
  deriving BEq, Hashable, Inhabited

/-- A number that another module, or the host, knows. -/
structure Given extends Symbol where
  type : ValueType
  deriving Inhabited

structure Import where
  module : String
  name : String
  type : Nat
  deriving Inhabited

structure Function where
  type : Nat
  locals : Array ValueType
  body : Array Instruction
  deriving Inhabited

inductive ExportKind where
  | function | table | memory | number

def ExportKind.code : ExportKind → UInt8
  | .function => 0
  | .table => 1
  | .memory => 2
  | .number => 3

structure Export where
  name : String
  kind : ExportKind
  index : Nat

/-- The types of functions, and their bodies as written by `Functions.add`: as bytes, for as instructions those of a large program
take more memory than there is. -/
structure Functions where
  types : Array Nat := #[]
  code : ByteArray := .empty

/-- Where the first function stands in the table. Place 0 is empty: it means that there is no function, and a call of it traps. -/
def firstElement : Nat := 1

/-- The table that a module goes on with: another module's export, which has so many places. -/
structure TableImport where
  module : String
  name : String
  size : Nat

/-- The table holds the functions of `elements` from `firstElement` on, or behind what a `table` has that is another module's: then
`start` brings them there (`Instruction.growTable`), and a new instance runs it at once. The one memory is the host's, which shares it between the
instances of the module, so the data are passive: `Instruction.copyData` brings them there. -/
structure Module where
  types : Array FunctionType := #[]
  imports : Array Import := #[]
  /-- What the memory's addresses are. -/
  addresses : ValueType := .i32
  given : Array Given := #[]
  /-- Numbers of its own behind them, each of this type and so much after a given one. -/
  numbers : Array (ValueType × Nat × Nat) := #[]
  /-- What the functions may keep on the stack together, if that is counted (`Function.counted`): a number that changes, behind those. -/
  depth : Option Nat := none
  functions : Functions := {}
  elements : Array Nat := #[]
  table : Option TableImport := none
  start : Option Nat := none
  /-- Of the memory at the start. -/
  pages : Nat := 1
  exports : Array Export := #[]
  data : ByteArray := .empty
  /-- The functions' names by index, for what a trap prints. -/
  names : Array (Nat × String) := #[]

/-! ## Bytes -/

abbrev Writer := StateM ByteArray

/-- `memory.init`: takes where in the memory, where in the data, and how many bytes. -/
def Instruction.copyData : Instruction := .plain #[0xfc, 8, 0, 0]
/-- `table.grow` by empty places: takes how many, and gives how many there were. -/
def Instruction.growTable (count : Instruction) : Array Instruction := #[.plain #[0xd0, 0x70], count, .plain #[0xfc, 15, 0]]
/-- `table.init`: takes where in the table, where in the elements, and how many. -/
def Instruction.copyElements : Instruction := .plain #[0xfc, 12, 0, 0]

private def low7 : Nat := 0x7f
private def more : UInt8 := 0x80
private def signBit : Nat := 0x40

def byte (value : UInt8) : Writer Unit := modify (·.push value)
def raw (bytes : ByteArray) : Writer Unit := modify (· ++ bytes)

partial def unsigned (value : Nat) : Writer Unit := do
  let low := (value &&& low7).toUInt8
  let rest := value >>> 7
  if rest == 0 then byte low else byte (low ||| more); unsigned rest

partial def signed (value : Int) : Writer Unit := do
  let low := (value.emod (low7 + 1)).toNat
  let rest := value >>> 7
  if (rest == 0 && low &&& signBit == 0) || (rest == -1 && low &&& signBit != 0) then
    byte low.toUInt8
  else
    byte (low.toUInt8 ||| more)
    signed rest

def littleEndian (size : Nat) (value : Nat) : Writer Unit :=
  size.forM fun at_ _ => byte (value >>> (8 * at_)).toUInt8

/-- A 32-bit number may take this many bytes, and always as many when its place is kept free. -/
def lengthBytes : Nat := 5

/-- The content after its length, which is filled in when the content stands: nothing is written twice. -/
def sized (content : Writer Unit) : Writer Unit := do
  let place := (← get).size
  lengthBytes.forM fun _ _ => byte 0
  content
  let length := (← get).size - place - lengthBytes
  lengthBytes.forM fun at_ _ =>
    let low := ((length >>> (7 * at_)) &&& low7).toUInt8
    modify (·.set! (place + at_) (if at_ + 1 < lengthBytes then low ||| more else low))

def text (value : String) : Writer Unit := do
  let bytes := value.toUTF8
  unsigned bytes.size
  raw bytes

def vector (items : Array α) (write : α → Writer Unit) : Writer Unit := do
  unsigned items.size
  items.forM write

def blockType : BlockType → Writer Unit
  | none => byte 0x40
  | some type => byte type.code

mutual
partial def instruction : Instruction → Writer Unit
  | .plain code => code.forM byte
  | .memory code align offset => do byte code; unsigned align; unsigned offset
  | .constI32 value => do byte 0x41; signed value.toInt32.toInt
  | .constI64 value => do byte 0x42; signed value.toInt64.toInt
  | .constF32 bits => do byte 0x43; littleEndian 4 bits.toNat
  | .constF64 bits => do byte 0x44; littleEndian 8 bits.toNat
  | .past type given offset => do byte 0x23; unsigned given; instruction (type.number offset); byte (if type == .i64 then 0x7c else 0x6a)
  | .localGet index => do byte 0x20; unsigned index
  | .localSet index => do byte 0x21; unsigned index
  | .localTee index => do byte 0x22; unsigned index
  | .call function => do byte 0x10; unsigned function
  | .returnCall function => do byte 0x12; unsigned function
  | .callIndirect type => do byte 0x11; unsigned type; unsigned 0
  | .returnCallIndirect type => do byte 0x13; unsigned type; unsigned 0
  | .block type body => do byte 0x02; blockType type; instructions body
  | .loop type body => do byte 0x03; blockType type; instructions body
  | .branchIf type yes no => do
    byte 0x04; blockType type
    yes.forM instruction
    unless no.isEmpty do byte 0x05
    instructions no
  | .jump label => do byte 0x0c; unsigned label
  | .jumpIf label => do byte 0x0d; unsigned label
  | .jumpTable labels otherwise => do byte 0x0e; vector labels unsigned; unsigned otherwise

/-- A body with its `end`. -/
partial def instructions (body : Array Instruction) : Writer Unit := do
  body.forM instruction
  byte 0x0b
end

def valueTypes (list : Array ValueType) : Writer Unit := vector list (byte ·.code)

/-- Neighbours of the same type are counted together. -/
def locals (list : Array ValueType) : Writer Unit :=
  let runs := list.foldl (init := #[]) fun (runs : Array (Nat × ValueType)) type =>
    match runs.back? with
    | some (count, last) => if last == type then runs.pop.push (count + 1, type) else runs.push (1, type)
    | none => #[(1, type)]
  vector runs fun (count, type) => do unsigned count; byte type.code

def bodyBytes (function : Function) : Writer Unit :=
  sized do locals function.locals; instructions function.body

/-! ### A counted depth

How much stack a function keeps in machine code is not the same on every processor. So a module can count for itself, by the parameters
and locals of each function (`stackCost`), and end by a trap where that is more than it may be. A number has what is left: each function that
calls another takes its own share from it when it begins and keeps the rest, which it writes back before each call. So nothing is to be done
when a call comes back, a function that calls none costs nothing, and each stack of a program counts for itself. -/

/-- The number, which is the first of the module's own, for only a module that is whole in itself is counted. -/
def depthNumber : Nat := 0
/-- What a function keeps besides its parameters and locals. -/
def stackCostOfAny : Nat := 64
def stackCostOfLocal : Nat := 8
def stackCost (params locals : Nat) : Nat := stackCostOfAny + stackCostOfLocal * (params + locals)
/-- What is left when the limit was passed, so that whoever runs the module knows this trap from others. -/
def nothingLeft : Instruction := .constI32 (-1)

private def readDepth : Instruction := .plain #[0x23, depthNumber.toUInt8]
private def writeDepth : Instruction := .plain #[0x24, depthNumber.toUInt8]
private def add32 : Instruction := .plain #[0x6a]
private def subtract32 : Instruction := .plain #[0x6b]
private def isLess32 : Instruction := .plain #[0x48]
private def unreachable : Instruction := .plain #[0x00]

partial def Instruction.callsBack : Instruction → Bool
  | .call _ | .callIndirect _ => true
  | .block _ body | .loop _ body => body.any callsBack
  | .branchIf _ yes no => yes.any callsBack || no.any callsBack
  | _ => false

/-- The code with the rest, which the local `left` has, written before each call; before one that takes the function's place its own
share too. -/
partial def countedCalls (left : Nat) (cost : Instruction) (code : Code) : Code :=
  code.flatMap fun
    | call@(.call _) | call@(.callIndirect _) => #[.localGet left, writeDepth, call]
    | call@(.returnCall _) | call@(.returnCallIndirect _) => #[.localGet left, cost, add32, writeDepth, call]
    | .block type body => #[.block type (countedCalls left cost body)]
    | .loop type body => #[.loop type (countedCalls left cost body)]
    | .branchIf type yes no => #[.branchIf type (countedCalls left cost yes) (countedCalls left cost no)]
    | other => #[other]

def Function.counted (function : Function) (params : Nat) : Function :=
  if !function.body.any Instruction.callsBack then function else
    let left := params + function.locals.size
    let cost := .constI32 (stackCost params (function.locals.size + 1)).toUInt32
    let begins := #[readDepth, cost, subtract32, .localTee left, .constI32 0, isLess32,
      .branchIf none #[nothingLeft, writeDepth, unreachable] #[]]
    { function with locals := function.locals.push .i32, body := begins ++ countedCalls left cost function.body }

def Functions.add (functions : Functions) (function : Function) : Functions :=
  let { types, code := written } := functions
  { types := types.push function.type, code := ((bodyBytes function).run written).2 }

inductive Section where
  | custom | type | import | function | table | memory | global | export | start | element | code | data | dataCount

def writeSection (kind : Section) (content : Writer Unit) : Writer Unit := do
  byte kind.ctorIdx.toUInt8
  sized content

def memoryImport : String × String := ("env", "memory")
/-- As many pages as 32 bits can name; with wider addresses as many as the runtime can link by the 31 bits that a count leaves
(`Runtime/Memory.lean`), 16 GB. -/
def mostPages (addresses : ValueType) : Nat := if addresses == .i64 then 0x40000 else 0x10000
/-- A memory that instances share has both bounds. -/
def sharedMemory (addresses : ValueType) (pages : Nat) : Writer Unit := do
  byte (if addresses == .i64 then 7 else 3); unsigned pages; unsigned (mostPages addresses)

/-- A limit with a lower bound only. -/
def atLeast (size : Nat) : Writer Unit := do byte 0; unsigned size

def functionReference : UInt8 := 0x70

/-- The type of a number that stays as it is. -/
def constantNumber (type : ValueType) : Writer Unit := do byte type.code; byte 0
def changingNumber (type : ValueType) : Writer Unit := do byte type.code; byte 1

def Module.write (module : Module) : Writer Unit := do
  raw "\x00asm".toUTF8
  littleEndian 4 1
  writeSection .type <| vector module.types fun type => do byte 0x60; valueTypes type.params; valueTypes type.results
  writeSection .import do
    unsigned (module.imports.size + module.given.size + module.table.toArray.size + 1)
    for entry in module.imports do text entry.module; text entry.name; byte ExportKind.function.code; unsigned entry.type
    for { module, name, type } in module.given do text module; text name; byte ExportKind.number.code; constantNumber type
    text memoryImport.1; text memoryImport.2; byte ExportKind.memory.code; sharedMemory module.addresses module.pages
    if let some { module, name, size } := module.table then
      text module; text name; byte ExportKind.table.code; byte functionReference; atLeast size
  writeSection .function <| vector module.functions.types unsigned
  if module.table.isNone then
    writeSection .table do unsigned 1; byte functionReference; atLeast (firstElement + module.elements.size)
  unless module.numbers.isEmpty && module.depth.isNone do
    writeSection .global do
      unsigned (module.numbers.size + module.depth.toArray.size)
      for (type, given, offset) in module.numbers do constantNumber type; instructions #[.past type given offset]
      for depth in module.depth do changingNumber .i32; instructions #[.constI32 depth.toUInt32]
  writeSection .export <| vector module.exports fun entry => do
    text entry.name; byte entry.kind.code; unsigned entry.index
  if let some start := module.start then writeSection .start <| unsigned start
  writeSection .element do
    unsigned 1
    if module.table.isNone then unsigned 0; instructions #[.constI32 firstElement.toUInt32]
    else unsigned 1; byte ExportKind.function.code
    vector module.elements unsigned
  writeSection .dataCount <| unsigned 1
  writeSection .code do unsigned module.functions.types.size; raw module.functions.code
  writeSection .data do unsigned 1; byte 1; unsigned module.data.size; raw module.data
  writeSection .custom do
    text "name"
    byte 1
    sized <| vector module.names fun (index, name) => do unsigned index; text name

def Module.bytes (module : Module) : ByteArray := (module.write.run .empty).2

end Backend.Wasm
