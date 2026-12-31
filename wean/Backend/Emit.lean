import wean.Backend.Address
import wean.Backend.Foreign
import wean.Backend.Layout
import wean.Backend.Library
import wean.Backend.Names
import wean.Backend.Pattern
import Lean.Compiler.IR.CompilerM
import Lean.Compiler.ExportAttr
import Lean.Compiler.InitAttr
import Lean.Compiler.InlineAttrs
import Lean.Compiler.NameMangling
import Lean.Compiler.ModPkgExt
import Lean.Compiler.LCNF.Types

/-!
Lean's IR to one WebAssembly module (notes/backend.md). What a construct means is what `LCNF/EmitC.lean` and `lean.h`
say; what `main` and the initializers reach is emitted, each part when it is first asked for.
-/

namespace Backend
open Lean Wasm Layout
open Lean.IR hiding Expr
open Address (small nothing isSmall loadField storeField scalarBase scalarAt)
variable [Target]

/-! ## What is emitted -/

/-- A function of the module. -/
inductive Part where
  | body (name : Name)
  /-- Computes a constant and keeps it. -/
  | constant (name : Name)
  /-- What a closure calls: it takes the address of the arguments. -/
  | entry (name : Name)
  /-- Stands for a function nobody provides. -/
  | missing (name : Name)
  /-- Runs the initializers of the program's own modules. -/
  | initialize
  /-- Runs those of one module of a plugin, for these phases, after those of its imports. It gives the result of an action. -/
  | initializer (module : Nat) (phases : IRPhases)
  | start
  deriving BEq, Hashable, Inhabited

def Part.label : Part → String
  | .body name => toString name
  | .constant name => s!"constant {name}"
  | .entry name => s!"entry {name}"
  | .missing name => s!"missing {name}"
  | .initialize => "initialize"
  | .initializer module phases => s!"initializer {module} {repr phases}"
  | .start => "start"

/-- What may put its body in the place of a call: most of a small function would be the call. -/
inductive Openness where
  /-- Nothing: within such a body all calls stay calls. -/
  | nothing
  /-- The functions of the runtime that are marked `@[inline]`: Lean's compiler does not see them behind an external
  declaration. -/
  | marked
  /-- All small functions too. -/
  | small
  deriving BEq, Inhabited

/-- What may be opened within the body of what was opened. -/
def Openness.within : Openness → Openness
  | .small => .marked
  | .marked | .nothing => .nothing

/-- The parts of a body up to which a function is small. -/
def mostParts := 12
/-- A function that has so many locals already opens no small ones any more: engines take no function of more than 50000. -/
def fullLocals := 10000

/-- What a declaration's use becomes. -/
inductive Callee where
  /-- A function, with its declaration if its body can stand in the place of the call. -/
  | function (index : Nat) (opened : Option (Openness × Decl) := none)
  | inline (pattern : Pattern)
  | constant
  deriving Inhabited

/-- What a plugin is told when it is loaded: where its data and its places in the table begin. -/
inductive Start where
  | data | table
def starts : List Start := [.data, .table]
def Start.symbol : Start → Symbol
  | .data => ⟨"start", "data"⟩
  | .table => ⟨"start", "table"⟩
/-- What its places are: the table counts with 32 bits, whatever an address takes. -/
def Start.type : Start → ValueType
  | .data => Address.type
  | .table => .i32

/-- A place in the memory or in the table: a number, or one so much after a given one. -/
structure Place where
  type : ValueType
  given : Option Nat := none
  offset : Nat
  deriving Inhabited

def Place.code : Place → Instruction
  | { type, given := none, offset } => type.number offset
  | { type, given := some start, offset } => .past type start offset

/-- A constant's place in the static data: the value, and behind it whether that is computed. It lies in the memory, where
every instance of the module finds it. -/
structure Kept where
  place : Place
  type : ValueType
  deriving Inhabited

def Kept.valueBytes : Nat := 8
def Kept.bytes : Nat := valueBytes + wordBytes

/-- The next place for a value of 8 bytes. -/
def aligned (address : Nat) : Nat := (address + 7) / 8 * 8

/-- Bytes that lie in the memory when the program starts. -/
structure Data where
  address : Nat
  bytes : ByteArray

structure Program extends Names where
  /-- The declarations by the name they are exported under. -/
  exports : Std.HashMap String Name
  /-- Of each module what initializes its constants, in their order; the anonymous name marks an action to run. -/
  initializersIn : Array (Array (Name × Name))
  /-- All of these. -/
  initializers : Std.HashMap Name Name
  /-- The actions and constants of the start, in order. -/
  atStart : Array Name
  /-- Of each module, whether the program can ask for its functions by name; none if it never asks. -/
  asked : Array Bool
  /-- The function that the program runs. -/
  main : Name
  /-- The library with the C that the packages of the program bring. -/
  foreign : Option String := none
  /-- What the program is made on, if it is not whole in itself, and of each module whether it is there. -/
  library : Option Library := none
  /-- Whether its calls are counted (`Wasm.Function.counted`). -/
  counted : Bool := false
  held : Array Bool := #[]
  /-- Whether it comes into a program that runs already. -/
  isPlugin : Bool := false
  /-- Of each module that another plugin has, what that shows it as. -/
  elsewhere : Array (Option String) := #[]

/-- Where the program's own data and places in the table begin. -/
def Program.dataStart (program : Program) : Nat :=
  if program.isPlugin then 0 else program.library.elim dataAt fun library => aligned library.bounds.dataEnd
def Program.firstElement (program : Program) : Nat :=
  if program.isPlugin then 0 else program.library.elim Wasm.firstElement (·.bounds.tableEnd)
/-- One of the program's own places. -/
def Program.own (program : Program) (start : Start) (offset : Nat) : Place :=
  { type := start.type, given := if program.isPlugin then some start.ctorIdx else none, offset }

structure State where
  types : Array FunctionType := #[]
  typeIndex : Std.HashMap FunctionType Nat := {}
  imports : Array Wasm.Import := #[]
  importIndex : Std.HashMap String Nat := {}
  given : Array Given := #[]
  parts : Array Part := #[]
  partIndex : Std.HashMap Part Nat := {}
  elements : Array Nat := #[]
  elementIndex : Std.HashMap Part Nat := {}
  /-- What can be asked for by name, and where in the table it stands. -/
  known : Std.HashMap Name Nat := {}
  kept : Std.HashMap Name Kept := {}
  data : Array Data := #[]
  dataEnd : Nat
  texts : Std.HashMap String Nat := {}
  numbers : Std.HashMap Nat Nat := {}
  /-- The functions of the library, or of other plugins, that the program calls. -/
  borrowed : Array Part := #[]
  /-- What nobody provides. -/
  missing : Array String := #[]

abbrev Emitter := ReaderT Program <| StateRefT State IO

def own (start : Start) (offset : Nat) : Emitter Place := return (← read).own start offset

def refuse (message : String) : Emitter α := throw <| IO.userError message

/-! ## Types and declarations -/

def valueType : IRType → Emitter ValueType
  | .float => return .f64
  | .float32 => return .f32
  | .uint64 | .usize => return .i64
  | .uint8 | .uint16 | .uint32 => return .i32
  | .struct .. | .union .. => refuse "a value of several parts on the stack is not supported"
  | _ => return Address.type

def zeroOf : ValueType → Instruction
  | .i32 => .constI32 0
  | .i64 => .constI64 0
  | .f32 => .constF32 0
  | .f64 => .constF64 0

def declarationOf (name : Name) : Emitter Decl := do
  match (← read).declaration? name with
  | some declaration => return declaration
  | none => refuse s!"no compiled form of {name}"

def passed (params : Array Param) : Array Param := params.filter (exists? ·.ty)

def functionTypeOf (declaration : Decl) : Emitter FunctionType :=
  return { params := ← (passed declaration.params).mapM (valueType ·.ty)
           results := #[← valueType declaration.resultType] }

def typeIndexOf (type : FunctionType) : Emitter Nat := do
  if let some index := (← get).typeIndex[type]? then return index
  modifyGet fun state =>
    let index := state.types.size
    (index, { state with types := state.types.push type, typeIndex := state.typeIndex.insert type index })

/-- Of a function in the table: it takes the address of its arguments. -/
def entryType : FunctionType := ⟨#[Address.type], #[Address.type]⟩

/-! What the library has -/

/-- By which the library knows a name of its modules. -/
def heldKey? (name : Name) : Emitter (Option (Library × UInt64)) := do
  let { library, held, toNames := names, .. } ← read
  let some library := library | return none
  return do
    let (module, key) ← names.key? name
    if held.getD module false then some (library, key) else none

def partKey : Part → Option (Name × UInt64)
  | .body name => some (name, 1)
  | .constant name => some (name, 2)
  | .entry name => some (name, 3)
  | .missing _ | .initialize | .initializer .. | .start => none

def partType : Part → Emitter FunctionType
  | .body name | .missing name => do functionTypeOf (← declarationOf name)
  | .entry _ | .initializer .. => return entryType
  | .constant _ | .initialize | .start => return ⟨#[], #[]⟩

/-- What the library's rows say of a part. -/
def heldPart? (rows : Library → Rows) (part : Part) : Emitter (Option Nat) := do
  let some (name, kind) := partKey part | return none
  let some (library, key) ← heldKey? name | return none
  return (rows library).find? (mixHash kind key)

def initializerName (env : Environment) (module : Nat) (phases : IRPhases) : String :=
  mkModuleInitializationFunctionName env.header.modules[module]!.module (env.getModulePackageByIdx? module) phases

/-- What a plugin shows of itself for others, with the module it is of. What is of use to one function alone each has itself. -/
def shownAs? (names : Names) : Part → Option (Nat × String)
  | .initializer module phases => some (module, initializerName names.env module phases)
  | part => do
    let (name, kind) ← partKey part
    if part matches .entry _ || isOfOneFunction name then none else
    let (module, key) ← names.key? name
    return (module, toString (mixHash kind key))

/-- What a constant's place is shown as, beside the function that computes it. -/
def placeShownAs (constant : String) : String := constant ++ ".place"

/-- A part that another plugin has. -/
def elsewhere? (part : Part) : Emitter (Option Symbol) := do
  let { toNames := names, elsewhere, .. } ← read
  return do
    let (module, name) ← shownAs? names part
    return { module := ← elsewhere.getD module none, name }

def give (symbol : Symbol) (type : ValueType) : Emitter Nat :=
  modifyGet fun state => (state.given.size, { state with given := state.given.push { toSymbol := symbol, type } })

def importLibrary (symbol : Symbol) (type : FunctionType) : Emitter Nat := do
  let entry := { module := symbol.module, name := symbol.name, type := ← typeIndexOf type }
  modifyGet fun state => (state.imports.size, { state with imports := state.imports.push entry })

/-- A part that the program has not itself. -/
def borrowed? (part : Part) : Emitter (Option Symbol) := do
  if let some { stamp, .. } := (← read).library then
    if let some symbol ← heldPart? (·.functions) part then return some { module := stamp, name := toString symbol }
  elsewhere? part

/-- Imports have the first indices. A function of the library that is found while bodies are written has its own only when all
are written once more (`moduleOf`). -/
def partIndexOf (part : Part) : Emitter Nat := do
  if let some index := (← get).partIndex[part]? then return index
  if let some symbol ← borrowed? part then
    let index ← importLibrary symbol (← partType part)
    modify fun state => { state with
      borrowed := state.borrowed.push part, partIndex := state.partIndex.insert part index }
    return index
  modifyGet fun state =>
    let index := state.imports.size + state.parts.size
    (index, { state with parts := state.parts.push part, partIndex := state.partIndex.insert part index })

/-- Room in the static data, which is zero at first. -/
def reserved (bytes : Nat) : Emitter Place := do
  own .data (← modifyGet fun state =>
    let address := aligned state.dataEnd
    (address, { state with dataEnd := address + bytes }))

def keptOf (name : Name) (type : ValueType) : Emitter Kept := do
  if let some kept := (← get).kept[name]? then return kept
  if let some offset ← heldPart? (·.constants) (.constant name) then return { place := { type := Start.data.type, offset }, type }
  let place ← match ← elsewhere? (.constant name) with
    | some symbol => 
      let type := Start.data.type
      pure { type, given := some (← give { symbol with name := placeShownAs symbol.name } type), offset := 0 }
    | none => reserved Kept.bytes
  let kept := { place, type }
  modify fun state => { state with kept := state.kept.insert name kept }
  return kept

/-! ## What a use means -/

def wasmBackend : Name := `wasm

/-- How a declaration without a body is provided; what is said for C names a function of the runtime too. A backend
that a macro names has the macro's scopes. -/
def externalForm (data : ExternAttrData) : Option ExternEntry :=
  let entryFor (backend : Name) := data.entries.find? fun entry =>
    entry.backend == `all || entry.backend.eraseMacroScopes == backend
  entryFor wasmBackend <|> entryFor `c

/-- What the runtime calls an address. -/
def placeType : Name := `Runtime.Address

/-- The host knows no objects: its function gives a number or nothing. -/
def hostGives (declaration : Decl) : Bool := declaration.resultType.isScalar

/-- The types of a function's parameters as they are declared. -/
def declaredParams : Expr → List Expr
  | .forallE _ type body _ => type :: declaredParams body
  | _ => []

/-- Which parameters are places in the memory, for the host to make pointers of them. A type of 32 bits tells it by itself, for C's
numbers have 64; with wide addresses it stands behind the function's name, as `read@2`: the second is one. -/
def placesMark (declaration : Decl) : Emitter String := do
  if Target.width matches .narrow then return ""
  let types : List Expr := ((← read).env.find? declaration.name).elim [] (declaredParams ·.type)
  let isPlace (index : Nat) : Bool := types[index]?.any (·.isConstOf placeType)
  let passed := declaration.params.zipIdx.filter (exists? ·.1.ty)
  let places := passed.zipIdx.filterMap fun ((_, index), at_) => if isPlace index then some (toString (at_ + 1)) else none
  return if places.isEmpty then "" else "@" ++ String.join places.toList

/-- A host's function is named `module.function`. -/
def importOf (name : String) (declaration : Decl) : Emitter Unit := do
  let [module, function] := name.splitOn "." | refuse s!"a host's function is named module.function, not {name}"
  let function := function ++ (← placesMark declaration)
  let type ← functionTypeOf declaration
  let type ← typeIndexOf (if hostGives declaration then type else { type with results := #[] })
  if let some known := (← get).importIndex[name]? then
    if ((← get).imports[known]?.map (·.type)) == some type then return
    refuse s!"{declaration.name}: the host's {name} is declared with another type too"
  modify fun state => { state with
    importIndex := state.importIndex.insert name state.imports.size
    imports := state.imports.push { module, name := function, type } }

/-! The functions of C that a package brings are imports of the module `c:<library>`, where an i32 is a number. -/

def foreignModule (library : String) : String := "c:" ++ library
def foreignKey (symbol : String) : String := foreignModule symbol
def foreignRefusal? (declaration : Decl) : Option String :=
  Foreign.refusal? ((passed declaration.params).map (·.ty)) declaration.resultType

/-- What C leaves above the bits of a small number means nothing. -/
def narrowing : IRType → Code
  | .uint8 => #[.constI32 0xff, named "i32.and"]
  | .uint16 => #[.constI32 0xffff, named "i32.and"]
  | _ => #[]

def foreignImportOf (library symbol : String) (declaration : Decl) : Emitter Unit := do
  let type ← typeIndexOf (← functionTypeOf declaration)
  if let some known := (← get).importIndex[foreignKey symbol]? then
    unless (← get).imports[known]!.type == type do refuse s!"{declaration.name}: {symbol} is declared with another type too"
    return
  modify fun state => { state with
    importIndex := state.importIndex.insert (foreignKey symbol) state.imports.size
    imports := state.imports.push { module := foreignModule library, name := symbol, type } }

def sameSignature (user provider : Decl) : Emitter Unit := do
  let (wanted, given) := (← functionTypeOf user, ← functionTypeOf provider)
  unless wanted == given do
    refuse s!"{provider.name} is exported for {user.name} with another type: {repr given}, not {repr wanted}"
  for wanted in passed user.params, given in passed provider.params do
    if wanted.ty.isPossibleRef && given.ty.isPossibleRef && wanted.borrow != given.borrow then
      refuse s!"{provider.name} and {user.name} differ in what they borrow"

/-- A literal is a constant's whole value. -/
def literalOf : Decl → Option Instruction
  | .fdecl (body := .vdecl x type (.lit (.num value)) (.ret (.var y))) .. =>
    if x != y then none else
    match type with
    | .uint8 | .uint16 | .uint32 => some (.constI32 value.toUInt32)
    | .uint64 | .usize => some (.constI64 value.toUInt64)
    | _ => none
  | _ => none

/-- How many parts a body has: a value with fields has as many, and a count of owners is a load, a test and a store. -/
partial def partsOf : FnBody → Nat
  | .vdecl _ _ value rest => partsOfValue value + partsOf rest
  | .jdecl _ _ body rest => partsOf body + partsOf rest
  | .case _ _ _ alternatives => alternatives.foldl (init := 1) fun parts alternative => parts + partsOf alternative.body
  | .inc (b := rest) .. | .dec (b := rest) .. => 3 + partsOf rest
  | .set (b := rest) .. | .setTag (b := rest) .. | .uset (b := rest) .. | .sset (b := rest) .. | .del (b := rest) .. =>
    1 + partsOf rest
  | .ret _ | .jmp .. | .unreachable => 0
where
  partsOfValue : IR.Expr → Nat
    | .ctor _ fields | .reuse _ _ _ fields | .pap _ fields | .ap _ fields => 2 + fields.size
    | .reset count _ => 3 + 3 * count
    | _ => 1

/-- Whether a body calls the function that it is of. -/
partial def calls (name : Name) : FnBody → Bool
  | .vdecl _ _ value rest => (match value with | .fap other _ => other == name | _ => false) || calls name rest
  | .jdecl _ _ body rest => calls name body || calls name rest
  | .case _ _ _ alternatives => alternatives.any (calls name ·.body)
  | .set (b := rest) .. | .setTag (b := rest) .. | .uset (b := rest) .. | .sset (b := rest) .. | .del (b := rest) ..
  | .inc (b := rest) .. | .dec (b := rest) .. => calls name rest
  | .ret _ | .jmp .. | .unreachable => false

/-- A small function that does not call itself; what is marked `@[noinline]` stays a call. -/
def smallOf (declaration : Decl) : Emitter (Option (Openness × Decl)) := do
  let .fdecl (f := name) (body := body) .. := declaration | return none
  if partsOf body > mostParts || calls name body || Compiler.hasNoInlineAttribute (← read).env name then return none
  return some (.small, declaration)

/-- The function exported under a name, if it is marked to stand in the place of its calls. -/
def inlineOf (symbol : String) : Emitter (Option Decl) := do
  let { env, exports, .. } ← read
  let some name := exports[symbol]? | return none
  if Compiler.hasInlineAttribute env name then some <$> declarationOf name else return none

partial def calleeOf (name : Name) : Emitter Callee := do
  let declaration ← declarationOf name
  if (← read).initializers.contains name && declaration.params.isEmpty then return .constant
  match declaration with
  | .fdecl .. =>
    if let some literal := literalOf declaration then
      return .inline { words := #[.instruction literal], gives := true }
    if declaration.params.isEmpty then return .constant
    return .function (← partIndexOf (.body name)) (← smallOf declaration)
  | .extern (ext := ext) .. =>
    match externalForm ext with
    | some (.inline _ text) =>
      match patternOf text (passed declaration.params).size with
      | .ok pattern => return .inline pattern
      | .error message => refuse s!"{name}: {message}"
    | some (.standard backend symbol) =>
      if backend.eraseMacroScopes == wasmBackend then
        return .inline <| .afterArguments (passed declaration.params).size
          #[.instruction (.call (← get).importIndex[symbol]!)] (hostGives declaration)
      match (← read).exports[symbol]? with
      | some provider =>
        sameSignature declaration (← declarationOf provider)
        match ← calleeOf provider with
        | .function index small => return .function index (((← inlineOf symbol).map (.marked, ·)) <|> small)
        | callee => return callee
      | none =>
        match (← get).importIndex[foreignKey symbol]? with
        | some index =>
          return .inline <| .afterArguments (passed declaration.params).size
            ((#[Instruction.call index] ++ narrowing declaration.resultType).map .instruction) true
        | none => lacking name symbol
    | _ => lacking name (toString name)
where
  lacking (name : Name) (symbol : String) : Emitter Callee := do
    unless (← get).missing.contains symbol do
      modify fun state => { state with missing := state.missing.push symbol }
    return .function (← partIndexOf (.missing name))

/-- A function of the runtime by the name it is exported under. -/
def runtime (symbol : String) : Emitter Instruction := do
  let some name := (← read).exports[symbol]? | refuse s!"the runtime has no {symbol}"
  let .function index _ ← calleeOf name | refuse s!"{symbol} is no function"
  return .call index

/-- An action of the runtime, whose unit value nobody wants. -/
def action (symbol : String) (arguments : Array Instruction) : Emitter (Array Instruction) :=
  return arguments ++ #[← runtime symbol, named "drop"]

/-- Where a function that takes the address of its arguments stands in the table. -/
def elementOf (part : Part) : Emitter Place := do
  if let some place := (← get).elementIndex[part]? then return ← own .table place
  if let some offset ← heldPart? (·.elements) part then return { type := Start.table.type, offset }
  let first := (← read).firstElement
  let index ← partIndexOf part
  own .table (← modifyGet fun state =>
    let place := first + state.elements.size
    (place, { state with elements := state.elements.push index, elementIndex := state.elementIndex.insert part place }))

/-! ## Static data -/

/-- Puts an object that lasts into the static data and gives its address. -/
def lastingObject (tag : Tag) (other : UInt8) (content : Writer Unit) : Emitter Nat := do
  modifyGet fun state =>
    let write : Writer Unit := do
      littleEndian 4 lasting
      littleEndian 2 0
      byte other
      byte tag.code.toUInt8
      content
    let bytes := (write.run .empty).2
    let address := aligned state.dataEnd
    (address, { state with data := state.data.push { address, bytes }, dataEnd := address + bytes.size })

def textAt (value : String) : Emitter Place := do
  if let some address := (← get).texts[value]? then return ← own .data address
  let size := value.utf8ByteSize + 1
  let address ← lastingObject .string 0 do
    [size, size, value.length].forM (littleEndian wordBytes)
    raw value.toUTF8; byte 0
  modify fun state => { state with texts := state.texts.insert value address }
  own .data address

partial def limbs (value : Nat) : List Nat :=
  if value == 0 then [] else value % 2 ^ limbBits :: limbs (value >>> limbBits)

def numberAt (value : Nat) : Emitter Place := do
  if let some address := (← get).numbers[value]? then return ← own .data address
  let limbs := limbs value
  let address ← lastingObject .bigNumber 0 do
    match Target.width with
    | .narrow => littleEndian 4 limbs.length
    -- where the limbs are nobody asks: they follow
    | .wide => do littleEndian 4 limbs.length; littleEndian 4 limbs.length; littleEndian wordBytes 0
    limbs.forM (littleEndian (limbBits / 8))
  modify fun state => { state with numbers := state.numbers.insert value address }
  own .data address

/-! ## Functions -/

/-- A number of 32 bits, which is no address. -/
def constant (value : Nat) : Instruction := .constI32 value.toUInt32
def giveBack : Instruction := .plain #[0x0f]

/-! ## Constants, computed once -/

/-- A value's instruction, "load" or "store", by its type. -/
def ofType (type : ValueType) (action : String) : Instruction :=
  onMemory s!"{type.name}.{action}" 0

def Kept.isReady (kept : Kept) : Code := #[kept.place.code, onMemory "i32.load" valueBytes]
def Kept.setReady (kept : Kept) : Code := #[kept.place.code, constant 1, onMemory "i32.store" valueBytes]
def Kept.load (kept : Kept) : Code := #[kept.place.code, ofType kept.type "load"]
def Kept.store (kept : Kept) (value : Code) : Code := #[kept.place.code] ++ value ++ #[ofType kept.type "store"]


/-- A join point: how many blocks are around its own, and where its arguments go. -/
structure Join where
  depth : Nat
  params : Array Param

structure FunctionState where
  /-- The types of all locals, the parameters first. -/
  locals : Array ValueType := #[]
  /-- Where a variable is, and its type; what does not exist has no place. -/
  places : Std.HashMap Index (Option Nat × IRType) := {}
  joins : Std.HashMap Index Join := {}

/-- Where the value of a body goes that stands in the place of a call: to a local if anybody wants it, and out of the
block of that depth. -/
structure Goal where
  depth : Nat
  place : Option Nat

/-- The function being written, and its parameters. -/
structure Self where
  /-- Whether this is the whole function, not a body in the place of a call. -/
  isWhole : Bool := true
  name : Name
  params : Array Param
  /-- What may be opened within its body. -/
  opens : Openness := .nothing
  /-- None if its value is that of the whole function. -/
  goal : Option Goal := none

abbrev Body := ReaderT Self <| StateRefT FunctionState Emitter

def newLocal (type : ValueType) : Body Nat :=
  modifyGet fun state => (state.locals.size, { state with locals := state.locals.push type })

/-- Gives a variable its place. -/
def declare (x : VarId) (type : IRType) : Body (Option Nat) := do
  let place ← if exists? type then some <$> newLocal (← valueType type) else pure none
  modify fun state => { state with places := state.places.insert x.idx (place, type) }
  return place

def placeOf (x : VarId) : Body (Option Nat × IRType) := do
  match (← get).places[x.idx]? with
  | some place => return place
  | none => refuse s!"{(← read).name}: {x} is not declared"

def typeOf (x : VarId) : Body IRType := return (← placeOf x).2

def valueIn (x : VarId) : Body Instruction := do
  match (← placeOf x).1 with
  | some place => return .localGet place
  | none => return nothing

def argument : Arg → Body Instruction
  | .var x => valueIn x
  | .erased => return nothing

/-- The arguments a function takes, those that do not exist left out. -/
def argumentsFor (params : Array Param) (given : Array Arg) : Body Code := do
  unless params.size == given.size do
    refuse s!"{(← read).name}: a call with {given.size} arguments, not {params.size}"
  let mut code := #[]
  for param in params, value in given do
    if exists? param.ty then code := code.push (← argument value)
  return code

/-- Sets the parameters to what is on the stack. -/
def assignAll (params : Array Param) : Body Code := do
  let mut code := #[]
  for param in params.reverse do
    if let some place := (← placeOf param.x).1 then code := code.push (.localSet place)
  return code

/-! ### Memory -/

def loadOf : IRType → Nat → Instruction
  | .uint8 => onMemory "i32.load8_u"
  | .uint16 => onMemory "i32.load16_u"
  | .uint64 | .usize => onMemory "i64.load"
  | .float => onMemory "f64.load"
  | .float32 => onMemory "f32.load"
  | .uint32 => onMemory "i32.load"
  | _ => Address.load

def storeOf : IRType → Nat → Instruction
  | .uint8 => onMemory "i32.store8"
  | .uint16 => onMemory "i32.store16"
  | .uint64 | .usize => onMemory "i64.store"
  | .float => onMemory "f64.store"
  | .float32 => onMemory "f32.store"
  | .uint32 => onMemory "i32.store"
  | _ => Address.store

/-- Whether an object has one owner. -/
def isExclusive (x : Instruction) : Code := #[x, onMemory "i32.load" countAt, constant 1, named "i32.eq"]

/-- How the runtime names the boxes of values that do not fit into a small number. -/
def wideName : IRType → Option String
  | .uint32 => match Target.width with | .narrow => some "uint32" | .wide => none
  | .uint64 => some "uint64"
  | .usize => some "usize"
  | .float => some "float"
  | .float32 => some "float32"
  | _ => none

def boxOf (type : IRType) (x : Instruction) : Emitter Code :=
  match wideName type with
  | some name => return #[x, ← runtime s!"lean_box_{name}"]
  | none => return if type.isScalar then Address.boxed x else #[x]

def unboxOf (type : IRType) (x : Instruction) : Emitter Code :=
  match wideName type with
  | some name => return #[x, ← runtime s!"lean_unbox_{name}"]
  | none => return if type.isScalar then Address.unboxed x else #[x]

/-! ### Values -/

def inlined (pattern : Pattern) (given : Code) : Emitter Code := do
  let mut code := #[]
  for word in pattern.words do
    match word with
    | .argument index =>
      let some value := given[index]? | refuse s!"a pattern asks for argument {index + 1}"
      code := code.push value
    | .instruction instruction => code := code.push instruction
    | .landmark landmark => code := code ++ #[Address.constant landmark.address, Address.load 0]
    | .place symbol =>
      let some name := (← read).exports[symbol]? | refuse s!"the runtime has no {symbol}"
      unless (← functionTypeOf (← declarationOf name)) == entryType do refuse s!"{symbol} takes no address of arguments"
      code := code.push (← elementOf (.body name)).code
  return if pattern.gives then code else code.push nothing

/-- Reads a constant, which computes it the first time. -/
def readConstant (name : Name) : Emitter Code := do
  let kept ← keptOf name (← valueType (← declarationOf name).resultType)
  return kept.isReady ++ #[named "i32.eqz", .branchIf none #[.call (← partIndexOf (.constant name))] #[]] ++ kept.load

def callOf (callee : Callee) (name : Name) (given : Code) : Emitter Code :=
  match callee with
  | .function index _ => return given.push (.call index)
  | .inline pattern => inlined pattern given
  | .constant => readConstant name

/-- Follows an external constant to the one that provides it. -/
partial def providerOf (name : Name) : Emitter Name := do
  let .extern (ext := ext) .. ← declarationOf name | return name
  let some (.standard _ symbol) := externalForm ext | return name
  match (← read).exports[symbol]? with
  | some provider => providerOf provider
  | none => return name

def fullCall (name : Name) (given : Array Arg) : Body (Callee × Code) := do
  let callee ← calleeOf name
  return (callee, ← argumentsFor (← declarationOf name).params given)

def literal (value : LitVal) (type : IRType) : Emitter Instruction :=
  match value, type with
  | .str text, _ => Place.code <$> textAt text
  | .num value, .float => return .constF64 (Float.ofNat value).toBits
  | .num value, .float32 => return .constF32 (Float32.ofNat value).toBits
  | .num value, .uint64 | .num value, .usize => return .constI64 value.toUInt64
  | .num value, type =>
    if type.isScalar then return constant value
    else if value < smallLimit then return small value
    else Place.code <$> numberAt value

def setFields (place : Nat) (fields : Array Arg) : Body Code := do
  let mut code := #[]
  for field in fields, at_ in 0...fields.size do
    code := code ++ #[.localGet place, ← argument field, storeField at_]
  return code

def allocation (info : CtorInfo) : Emitter Code := do
  let scalarBytes := info.usize * usizeBytes + info.ssize
  let bytes := fieldsAt + info.size * wordBytes + aligned scalarBytes
  if bytes ≤ mostSmall then
    return #[constant (header bytes.toUInt32 info.size.toUInt32 info.cidx.toUInt32).toNat, ← runtime "wean_new_small"]
  return #[Address.constant info.cidx, Address.constant info.size, Address.constant scalarBytes, ← runtime "lean_alloc_ctor"]

/-- Writes the arguments of a closure's call and calls it. -/
def application (f : VarId) (given : Array Arg) : Body Code := do
  if given.size > mostArguments then
    refuse s!"{(← read).name}: a call with {given.size} arguments"
  let mut code := #[]
  for value in given, at_ in 0...given.size do
    code := code ++ #[Address.constant argumentsAt, ← argument value, Address.store (at_ * wordBytes)]
  return code ++ #[← valueIn f, Address.constant given.size, ← runtime "lean_apply"]

/-- The value of an expression that needs no place of its own. -/
def valueOf (type : IRType) : IR.Expr → Body Code
  | .proj index x => return #[← valueIn x, loadField index]
  | .uproj index x => return (scalarBase (← valueIn x)).push (loadOf .usize (scalarAt index 0))
  | .sproj words offset x => return (scalarBase (← valueIn x)).push (loadOf type (scalarAt words offset))
  | .fap name given => do
    let (callee, given) ← fullCall name given
    callOf callee (← providerOf name) given
  | .ap f given => application f given
  | .box from_ x => do boxOf from_ (← valueIn x)
  | .unbox x => do unboxOf type (← valueIn x)
  | .lit value => return #[← literal value type]
  | .isShared x => return isExclusive (← valueIn x) |>.push (named "i32.eqz")
  | .ctor info _ => return #[if type.isScalar then constant info.cidx else small info.cidx]
  | _ => do refuse s!"{(← read).name}: an expression that needs a place"

/-- Takes the fields out of an object with one owner, for its place to be used again. -/
def released (count : Nat) (x : Instruction) : Emitter Code := do
  let mut code := #[]
  for at_ in 0...count do
    code := code ++ (← action "lean_dec" #[x, loadField at_]) ++ #[x, nothing, storeField at_]
  return code

/-- Puts the value of an expression into a place. -/
def assign (place : Nat) (type : IRType) (value : IR.Expr) : Body Code := do
  match value with
  | .ctor info fields =>
    if info.isRef && !type.isScalar then
      return (← allocation info).push (.localSet place) ++ (← setFields place fields)
  | .reuse x info newTag fields =>
    let x ← valueIn x
    let retag := if newTag then #[x, constant info.cidx, onMemory "i32.store8" tagAt] else #[]
    return isSmall x ++ #[.branchIf (some Address.type) (← allocation info) (retag.push x), .localSet place]
      ++ (← setFields place fields)
  | .reset count x =>
    let x ← valueIn x
    return isExclusive x ++ #[.branchIf (some Address.type) ((← released count x).push x)
      ((← action "lean_dec_ref" #[x]).push nothing), .localSet place]
  | .pap name fixed =>
    let declaration ← declarationOf name
    let mut code := #[(← elementOf (.entry name)).code, Address.constant declaration.params.size, Address.constant fixed.size,
      ← runtime "lean_alloc_closure", .localSet place]
    for value in fixed, at_ in 0...fixed.size do
      code := code ++ #[.localGet place, ← argument value, Address.store (closureValuesAt + at_ * wordBytes)]
    return code
  | _ => pure ()
  return (← valueOf type value).push (.localSet place)

/-! ### Control -/

/-- The number a `case` looks at. -/
def tagOf (x : VarId) (type : IRType) : Body Code := do
  let x ← valueIn x
  if type.isScalar then return #[x]
  let ofObject := #[x, onMemory "i32.load8_u" tagAt]
  match type with
  | .tagged => return Address.unboxed x
  | .object => return ofObject
  | _ => return isSmall x ++ #[.branchIf (some .i32) (Address.unboxed x) ofObject]

/-- Whether a variable is the function's own value, and nothing comes after it. -/
def isLast (x : VarId) (rest : FnBody) : Body Bool := do
  let .ret (.var y) := rest | return false
  return x == y && (← read).goal.isNone

/-- A call whose value is the function's own, if that is what comes next. -/
def lastCall (x : VarId) (value : IR.Expr) (rest : FnBody) (depth : Nat) : Body (Option Code) := do
  unless ← isLast x rest do return none
  match value with
  | .fap name given =>
    if name == (← read).name && (← read).isWhole then
      let params := (← read).params
      return some <| (← argumentsFor params given) ++ (← assignAll params) ++ #[.jump (depth - 1)]
    let (.function index _, given) ← fullCall name given | return none
    return some <| given.push (.returnCall index)
  | .ap f given =>
    let code ← application f given
    let some (.call index) := code.back? | return none
    return some <| code.pop.push (.returnCall index)
  | _ => return none

/-- Whether what may be opened from this openness on is opened at this place. -/
def opensHere (wanted : Openness) : Body Bool := do
  match (← read).opens, wanted with
  | .small, .small => return (← get).locals.size < fullLocals
  | .small, _ => return true
  | here, _ => return here == wanted

/-- The function whose body goes in the place of its call, and the arguments. -/
def openedCall (value : IR.Expr) : Body (Option (Openness × Decl × Code)) := do
  let .fap name given := value | return none
  if (← read).opens == .nothing then return none
  let (.function _ (some (openness, called)), given) ← fullCall name given | return none
  return if ← opensHere openness then some (openness, called, given) else none

/-- Makes the arguments of a call the parameters of its body: an argument stays where it is, for nobody changes it
meanwhile. -/
def takeArguments (params : Array Param) (given : Code) : Body Code := do
  let mut code := #[]
  let mut places := {}
  for param in params.filter (!exists? ·.ty) do places := places.insert param.x.idx (none, param.ty)
  for param in passed params, value in given do
    let mut place := 0
    if let .localGet known := value then place := known else
      place ← newLocal (← valueType param.ty)
      code := code ++ #[value, .localSet place]
    places := places.insert param.x.idx (some place, param.ty)
  modify fun state => { state with places, joins := {} }
  return code

/-- The code of a body, after `done`. `depth` counts the blocks around it: a label is named by how many lie between. -/
partial def codeOf (depth : Nat) (done : Code) : FnBody → Body Code
  | .vdecl x type value rest => do
    if let some (openness, called, given) ← openedCall value then
      if ← isLast x rest then return done ++ (← opened depth openness called given none)
      if let place@(some _) ← declare x type then
        let inside ← opened (depth + 1) openness called given (some { depth, place })
        return ← codeOf depth (done.push (.block none inside)) rest
    if let some call ← lastCall x value rest depth then return done ++ call
    match ← declare x type with
    | some place => codeOf depth (done ++ (← assign place type value)) rest
    | none => codeOf depth (done ++ (← valueOf type value).push (named "drop")) rest
  | .jdecl join params body rest => do
    params.forM fun param => discard <| declare param.x param.ty
    modify fun state => { state with joins := state.joins.insert join.idx { depth, params } }
    let before ← codeOf (depth + 1) #[] rest
    codeOf depth (done.push (.block none before)) body
  | .set x index value rest => do
    codeOf depth (done ++ #[← valueIn x, ← argument value, storeField index]) rest
  | .setTag x tag rest => do
    codeOf depth (done ++ #[← valueIn x, constant tag, onMemory "i32.store8" tagAt]) rest
  | .uset x index value rest => do
    codeOf depth (done ++ scalarBase (← valueIn x) ++ #[← valueIn value, storeOf .usize (scalarAt index 0)]) rest
  | .sset x words offset value type rest => do
    codeOf depth (done ++ scalarBase (← valueIn x) ++ #[← valueIn value, storeOf type (scalarAt words offset)]) rest
  | .inc x count checked _ rest => do
    let symbol := if checked then "lean_inc" else "lean_inc_ref"
    let x ← valueIn x
    let call ← if count == 1 then counting depth symbol #[x] else counting depth (symbol ++ "_n") #[x, Address.constant count]
    codeOf depth (done ++ call) rest
  | .dec x _ checked _ rest => do
    codeOf depth (done ++ (← counting depth (if checked then "lean_dec" else "lean_dec_ref") #[← valueIn x])) rest
  | .del x rest => do codeOf depth (done ++ (← action "lean_del_object" #[← valueIn x])) rest
  | .case _ x type alternatives => do choice depth done (← tagOf x type) alternatives
  | .ret value => do
    let value ← argument value
    match (← read).goal with
    | none => return done ++ #[value, giveBack]
    | some goal =>
      let set := match goal.place with | some place => #[value, .localSet place] | none => #[]
      return done ++ set ++ #[.jump (depth - 1 - goal.depth)]
  | .jmp join given => do
    let some target := (← get).joins[join.idx]? | refuse s!"{(← read).name}: {join} is not declared"
    return done ++ (← argumentsFor target.params given) ++ (← assignAll target.params)
      ++ #[.jump (depth - 1 - target.depth)]
  | .unreachable => return done.push (named "unreachable")
where
  opened (depth : Nat) (openness : Openness) (called : Decl) (given : Code) (goal : Option Goal) : Body Code := do
    let .fdecl (f := name) (xs := params) (body := body) .. := called | refuse s!"{called.name} has no body"
    let { places, joins, .. } ← get
    let start ← takeArguments params given
    let code ← withReader (fun _ => { name, params, isWhole := false, opens := openness.within, goal }) <| codeOf depth start body
    modify fun state => { state with places, joins }
    return code
  /-- An action of the runtime on an object's count. -/
  counting (depth : Nat) (symbol : String) (given : Code) : Body Code := do
    if ← opensHere .marked then
      if let some called ← inlineOf symbol then
        return #[.block none (← opened (depth + 1) .marked called given (some { depth, place := none }))]
    action symbol given
  /-- The last alternative is taken for every other tag. -/
  choice (depth : Nat) (done tag : Code) (alternatives : Array Alt) : Body Code := do
    match alternatives with
    | #[] => return done.push (named "unreachable")
    | #[only] => codeOf depth done only.body
    | #[.ctor info first, second] =>
      let (yes, no) := (← codeOf (depth + 1) #[] first, ← codeOf (depth + 1) #[] second.body)
      if info.cidx == 0 then return done ++ tag ++ #[.branchIf none no yes, named "unreachable"]
      return done ++ tag ++ #[constant info.cidx, named "i32.eq", .branchIf none yes no, named "unreachable"]
    | _ =>
      let last := alternatives.size - 1
      let mut labels := #[]
      for alternative in alternatives.pop, at_ in 0...last do
        let .ctor info _ := alternative | refuse s!"{(← read).name}: a default before the last case"
        let missing := info.cidx + 1 - labels.size
        labels := (labels ++ Array.replicate missing last).set! info.cidx at_
      let mut code := tag.push (.jumpTable labels last)
      for alternative in alternatives, at_ in 0...alternatives.size do
        code ← codeOf (depth + last - at_) #[.block none code] alternative.body
      return done ++ code

/-- A function whose parameters are the first locals. -/
def functionWith (type : FunctionType) (self : Self) (body : Body Code) : Emitter Function := do
  let write : Body Code := do
    self.params.forM fun param => discard <| declare param.x param.ty
    body
  let (body, state) ← (write.run { self with opens := .small }).run { locals := #[] }
  return { type := ← typeIndexOf type, locals := state.locals.extract type.params.size, body }

def bodyOf (name : Name) : Emitter Function := do
  let declaration ← declarationOf name
  let .fdecl (xs := params) (body := body) .. := declaration | refuse s!"{name} has no body"
  functionWith (← functionTypeOf declaration) { name, params } do
    return #[.loop none (← codeOf 1 #[] body), named "unreachable"]

/-- Reads the arguments from where the caller put them. A constant has none and gives its value in a box. What has a boxed
form is entered by that alone, so its body stands here and not behind another call. -/
def entryOf (name : Name) : Emitter Function := do
  let declaration ← declarationOf name
  let read (at_ : Nat) : Code := #[.localGet 0, Address.load (at_ * wordBytes)]
  let params := declaration.params
  for param in params do
    if exists? param.ty && param.ty.isScalar then refuse s!"a closure of {name}, which takes values without a box"
  if let (true, .fdecl (body := body) ..) := (Compiler.LCNF.isBoxedName name, declaration) then
    return ← functionWith entryType { name, params := #[] } do
      -- the address of the arguments is the first local
      discard <| newLocal Address.type
      let mut start := #[]
      for param in params, at_ in 0...params.size do
        if let some place ← declare param.x param.ty then start := start ++ (read at_).push (.localSet place)
      return (← codeOf 0 start body).push (named "unreachable")
  let given := (params.zipIdx.filter (exists? ·.1.ty)).flatMap (read ·.2)
  let code ← callOf (← calleeOf name) name given
  functionWith entryType { name, params := #[] } do
    unless declaration.params.isEmpty && declaration.resultType.isScalar do return code
    discard <| newLocal Address.type
    let place ← newLocal (← valueType declaration.resultType)
    return code.push (.localSet place) ++ (← boxOf declaration.resultType (.localGet place))

/-- Ends the program with an action's error; its value otherwise. -/
def actionValue (name : Name) (place : Nat) : Emitter Code := do
  let result ← callOf (← calleeOf name) name #[]
  return result ++ #[.localTee place, onMemory "i32.load8_u" tagAt,
    .branchIf none (← action "wean_finish" #[.localGet place, Address.constant 0]) #[],
    .localGet place, loadField 0]

/-- A constant is never freed. -/
def lasts (type : IRType) (kept : Kept) : Emitter Code := do
  let mark ← if type.isScalar then pure #[] else action "lean_mark_persistent" kept.load
  return mark ++ kept.setReady

def constantOf (name : Name) : Emitter Function := do
  let declaration ← declarationOf name
  let type := declaration.resultType
  let kept ← keptOf name (← valueType type)
  functionWith ⟨#[], #[]⟩ { name, params := #[] } do
    let value ← match (← read' name) with
      | some initializer =>
        let place ← newLocal Address.type
        return (← actionValue initializer place) ++ (← keep type kept place)
      | none =>
        match declaration with
        | .fdecl .. => pure #[.call (← partIndexOf (.body name))]
        | .extern .. => callOf (← calleeOf name) name #[]
    return kept.store value ++ (← lasts type kept)
where
  read' (name : Name) : Emitter (Option Name) := return (← read).initializers[name]?
  keep (type : IRType) (kept : Kept) (place : Nat) : Emitter Code :=
    return #[.localSet place] ++ kept.store (← unboxOf type (.localGet place)) ++ (← lasts type kept)

/-- Names on the way out what the program lacks. -/
def missingOf (name : Name) : Emitter Function := do
  let declaration ← declarationOf name
  let reason := (← read).foreign.bind fun _ => foreignRefusal? declaration
  let text ← textAt (reason.elim (toString name) (s!"{name}, {·}"))
  functionWith (← functionTypeOf declaration) { name, params := #[] } do
    return #[text.code, ← runtime "wean_missing", named "unreachable"]

/-- Whether the function that the program runs gives its exit code. -/
def givesCode (env : Environment) (main : Name) : Bool :=
  match env.find? main with
  | some info => info.type.getForallBody.appArg!.constName? == some ``UInt32
  | none => false

def initializeOf : Emitter Function := do
  let mut code := #[]
  for name in (← read).atStart do
    if (← declarationOf name).params.isEmpty && !(← read).initializers[name]!.isAnonymous then
      code := code ++ (← readConstant name).push (named "drop")
    else
      code := code ++ (← actionValue name 0).push (named "drop")
  functionWith ⟨#[], #[]⟩ { name := `initialize, params := #[] } do
    discard <| newLocal Address.type
    return code

/-! ### The initializers of a plugin's modules (`emitInitFn` in lean/src/Lean/Compiler/LCNF/EmitC.lean) -/

/-- The phases that a module has initializers for. -/
def phasesOf (env : Environment) (module : Nat) : List IRPhases :=
  if env.header.moduleData[module]!.isModule then [.runtime, .comptime, .all] else [.all]

/-- For which phases the initializer of an import is called, if at all: what a module imports for the compiler alone runs
while the module's own code for the compiler does. -/
def phasesOfImport (phases : IRPhases) (imported : Lean.Import) : Option IRPhases :=
  if phases == .all then some .all
  else if imported.isMeta == (phases == .comptime) then some .runtime
  else none

/-- An initializer runs once, says so before it runs, and ends with the first error. -/
def initializerOf (module : Nat) (phases : IRPhases) : Emitter Function := do
  let { toNames := names, held, initializersIn, atStart, .. } ← read
  let { isModule, imports, .. } := names.env.header.moduleData[module]!
  let once : Kept := { place := ← reserved Kept.bytes, type := .i32 }
  let done ← action "lean_dec_ref" #[.localGet result]
  let tried (call : Code) : Code :=
    call ++ #[.localTee result, onMemory "i32.load8_u" tagAt, .branchIf none #[.localGet result, giveBack] #[]]
  let ofModule (module : Nat) (phases : IRPhases) : Emitter Code :=
    return tried #[Address.constant 0, .call (← partIndexOf (.initializer module phases))] ++ done
  let info : CtorInfo := { name := ``EST.Out.ok, cidx := 0, size := 1, usize := 0, ssize := 0 }
  let success := (← allocation info) ++ #[.localTee result, nothing, storeField 0, .localGet result]
  let mut code := once.isReady ++ #[.branchIf none (success.push giveBack) #[]] ++ once.setReady
  for imported in imports do
    let some index := names.env.getModuleIdx? imported.module | refuse s!"{imported.module} is not there"
    if held.getD index false then continue
    if let some phases := phasesOfImport phases imported then code := code ++ (← ofModule index phases)
  if isModule && phases == .all then
    code := code ++ (← ofModule module .runtime) ++ (← ofModule module .comptime)
  else
    for (name, initializer) in initializersIn[module]! do
      unless phases == .all || (phases == .comptime) == isMarkedMeta names.env (names.written name) do continue
      if atStart.contains name then continue
      if initializer.isAnonymous then
        code := code ++ tried (← callOf (← calleeOf name) name #[]) ++ done
      else
        let type := (← declarationOf name).resultType
        let kept ← keptOf name (← valueType type)
        let compute := tried (← callOf (← calleeOf initializer) initializer #[]) ++
          #[.localGet result, loadField 0, .localSet result] ++ kept.store (← unboxOf type (.localGet result)) ++ (← lasts type kept)
        code := code ++ kept.isReady ++ #[.branchIf none #[] compute]
  functionWith entryType { name := `initializer, params := #[] } do
    discard <| newLocal Address.type
    return code ++ success
where
  /-- The one local, which is the parameter that nobody asks for: C's initializers no longer look at it either. -/
  result := 0

/-- What comes after the initializers: the program's function, and the end. -/
def startOf : Emitter Function := do
  let mut code ← action "wean_initialized" #[]
  let main := (← read).main
  let given ← if (passed (← declarationOf main).params).isEmpty then pure #[] else pure #[← runtime "wean_arguments"]
  let result ← callOf (← calleeOf main) main given
  -- the tasks still in the queue run before the result, which lies on the stack, is looked at
  code := code ++ result ++ (← action "wean_finish_tasks" #[])
  code := code ++ (← action "wean_finish" (#[].push (Address.constant (givesCode (← read).env ((← read).written main)).toNat)))
  functionWith ⟨#[], #[]⟩ { name := `start, params := #[] } do return code

/-! ## What the running program can ask for by name -/

def isAsked (name : Name) : Emitter Bool := do
  let { env, asked, .. } ← read
  return !Compiler.LCNF.isBoxedName name &&
    (env.getModuleIdxFor? name).any fun index => asked.getD index false

/-- Enters a function, which then takes and gives values in boxes, or a constant. -/
def makeKnown (name : Name) : Emitter Unit := do
  unless ← isAsked name do return
  let boxed := Compiler.LCNF.mkBoxedName name
  let entry := if ((← read).declaration? boxed).isSome then boxed else name
  let place ← elementOf (.entry entry)
  modify fun state => { state with known := state.known.insert name place.offset }

def isProvided (declaration : Decl) : Emitter Bool := do
  let .extern (ext := ext) .. := declaration | return true
  match externalForm ext with
  | some (.inline _ text) => return (patternOf text (passed declaration.params).size).toBool
  | some (.standard _ symbol) => return (← read).exports.contains symbol
  | _ => return false

/-- What has no body can only be asked for. All that do not fit their providers are named at once. -/
def makeExternalsKnown (externals : Array Name) : Emitter Unit := do
  let mut faults := #[]
  for name in externals do
    if ← isAsked name then
      if let some declaration := (← read).declaration? name then
        if ← isProvided declaration then
          try
            discard <| calleeOf name
            makeKnown name
          catch fault => faults := faults.push (toString fault)
  unless faults.isEmpty do refuse ("\n".intercalate faults.toList)

/-- All functions that the program can ask for by name become part of it, as Lean's own programs hold its whole library:
what a program does not hold it interprets. -/
def takeAllAsked : Emitter Unit := do
  let { toNames := names, asked, .. } ← read
  let env := names.env
  for isAsked in asked, index in 0...asked.size do
    unless isAsked do continue
    for declaration in IR.declMapExt.getModuleIREntries env index do
      let .fdecl (f := name) .. := declaration | continue
      if Compiler.LCNF.isBoxedName name then continue
      let name := names.meant index name
      if let .constant ← calleeOf name then discard <| partIndexOf (.constant name)

/-- Such a table (Layout.lean) in the static data. In that of a plugin it is written at the start what lies below, and where its
places begin. -/
def tableOf (rows : Array (UInt64 × Nat)) (below : Bounds → Nat) : Emitter Nat := do
  let write ← Rows.write rows
  let below := (← read).library.elim 0 (below ·.bounds)
  modifyGet fun state =>
    let bytes := ((do [rows.size, below, 0].forM (littleEndian wordBytes); write : Writer Unit).run .empty).2
    let address := aligned state.dataEnd
    (address, { state with data := state.data.push { address, bytes }, dataEnd := address + bytes.size })

/-- The modules by the names that Lean gives their initializers. For a plugin it is the place in the
table, for a program too where the start leaves something to them; else none is told, as all has run. -/
def modulesAsked : Emitter (Array (UInt64 × Nat)) := do
  let { env, asked, isPlugin, initializersIn, atStart, .. } ← read
  let atStart := Std.HashSet.ofArray atStart
  let mut rows := #[]
  for module in env.header.modules, index in 0...env.header.modules.size do
    unless asked.getD index false do continue
    for phases in if isPlugin then phasesOf env index else if module.irPhases == .comptime then [] else [.runtime, .comptime, .all] do
      let isCalled := isPlugin || phases != .runtime && initializersIn[index]!.any (!atStart.contains ·.1)
      let place ← if isCalled then (·.offset) <$> elementOf (.initializer index phases) else pure 0
      rows := rows.push (hash (initializerName env index phases), place)
  return rows

def partCode : Part → Emitter Function
  | .body name => do makeKnown name; bodyOf name
  | .constant name => do makeKnown name; constantOf name
  | .entry name => entryOf name
  | .missing name => missingOf name
  | .initialize => initializeOf
  | .initializer module phases => initializerOf module phases
  | .start => startOf

/-! ## The program -/

/-- All entries of an attribute, module by module, the imports first. -/
def entriesOf [Inhabited α] (names : Names) (marks : ParametricAttribute α) : Array (Name × α) :=
  names.env.header.modules.mapIdx (fun index _ =>
    (marks.ext.getModuleEntries names.env index).map fun (name, value) => (names.meant index name, value)) |>.flatten

/-- Initializers of two kinds, each in its own order, in that of the file, which the C of Lean keeps. One of whose place the file of
the module says nothing stays behind the one before it. -/
def inOrderOfFile (env : Environment) (module : Nat) (builtin others : Array (Name × Name)) : Array (Name × Name) :=
  if builtin.isEmpty || others.isEmpty then builtin ++ others else
  let ranges := declRangeExt.getModuleEntries (level := .server) env module
  let withPlaces (own : Array (Name × Name)) := Id.run do
    let mut placed := []
    let mut last : Position := ⟨0, 0⟩
    for entry in own do
      if let some (_, { range, .. }) := ranges.find? (·.1 == entry.1) then last := range.pos
      placed := (last, entry) :: placed
    return placed.reverse
  ((withPlaces builtin).merge (withPlaces others) fun one other => !other.1.lt one.1).toArray.map (·.2)

/-- What initializes a module, in the order of its file. -/
def initializersOf (names : Names) (module : Nat) : Array (Name × Name) :=
  let env := names.env
  let regular := regularInitAttr.ext.getModuleEntries env module
  let others := (regularInitAttr.ext.getModuleIREntries env module).filter (!regular.contains ·)
  let own := inOrderOfFile env module (builtinInitAttr.ext.getModuleEntries env module) (regular ++ others)
  -- what is for the compiler comes after all else
  let (forCompiler, forProgram) := own.partition (isMarkedMeta env ·.1)
  (forProgram ++ forCompiler).map fun (name, initializer) => (names.meant module name, names.meant module initializer)

/-- What the interpreter of the runtime is exported under. -/
def interpreterSymbol : String := "wean_interpret"

inductive Kind where
  | program
  /-- Others are made on it, and find these modules in it; what else it has they may have themselves under the same names. -/
  | library (shown : NameSet)
  /-- It comes into a program that runs on the library, and brings these modules. -/
  | plugin (modules : NameSet)

/-- How a program is made. -/
structure Wishes where
  /-- It holds all that can be asked for by name. -/
  whole : Bool := false
  /-- The modules that are there for the compiler alone, whose initializers do not run. -/
  unstarted : NameSet := {}
  /-- It is a `module`: what its modules initialize for the compiler (`meta initialize`) runs when the compiler loads them. -/
  splitsPhases : Bool := false
  /-- The library with the C of its packages. -/
  foreign : Option String := none
  /-- The library that it is made on. -/
  library : Option Library := none
  /-- It counts how deep its calls go, and ends at `mostDepth`. -/
  counted : Bool := false
  kind : Kind := .program

/-- What the modules of the program export must not be the library's: that keeps to its own. -/
def exportsOf (names : Names) (held : Array Bool) : IO (Std.HashMap String Name) := do
  let mut exports : Std.HashMap String (Name × Bool) := {}
  for module in 0...names.env.header.modules.size do
    let isHeld := held.getD module false
    for (name, symbol) in exportAttr.ext.getModuleEntries names.env module do
      let symbol := symbol.toString
      if let some (other, true) := exports[symbol]? then
        unless isHeld do throw <| IO.userError s!"{name} is exported as {symbol}, which the library has as {other}"
      exports := exports.insert symbol (names.meant module name, isHeld)
  return exports.map fun _ => (·.1)

/-- The width of a runtime that has addresses of this type. -/
def widthOf? : IRType → Option Width
  | .uint32 => some .narrow
  | .uint64 => some .wide
  | _ => none

def programOf (names : Names) (provided : NameSet) (main : Name) (wishes : Wishes) : IO Program := do
  let { foreign, library, counted, kind, .. } := wishes
  if counted && !(library.isNone && kind matches .program) then
    throw <| IO.userError "only a program that is whole in itself can count its depth, not a library, nor what is made on one"
  if let some library := library then
    unless library.width == Target.width do
      throw <| IO.userError s!"the library has {library.width} addresses, and the program is to have {Target.width} ones"
  let held ← library.elim (pure #[]) (·.holds names.env)
  let isHeld (module : Nat) := held.getD module false
  let exports ← exportsOf names held
  if let some width := (exports["lean_alloc_ctor"]?.bind names.declaration?).bind (widthOf? ·.resultType) then
    unless width == Target.width do
      throw <| IO.userError s!"the runtime was compiled for {width} addresses, and the program is to have {Target.width} ones"
  let (modules, moduleNames) := (names.env.header.modules, names.env.header.moduleNames)
  let ofPlugin := match kind with | .plugin own => some own | _ => none
  let asked := match ofPlugin with
    | some own => moduleNames.map own.contains
    | none => if exports.contains interpreterSymbol then
        moduleNames.mapIdx fun index module => provided.contains module && !isHeld index else #[]
  if let some index := (List.range moduleNames.size).find? fun index => ofPlugin.isSome && isHeld index && asked[index]! then
    throw <| IO.userError s!"the library has {moduleNames[index]!} already"
  -- a program has nothing of a module that is there for the compiler alone
  let initializersIn := modules.mapIdx fun index module =>
    if module.irPhases == .comptime && ofPlugin.isNone then #[] else initializersOf names index
  let isStarted (index : Nat) := ofPlugin.isNone && !isHeld index && !wishes.unstarted.contains moduleNames[index]!
  -- a program that is code for the compiler itself starts with all
  let isLater (name : Name) := wishes.splitsPhases && !isMarkedMeta names.env (names.written main) &&
    isMarkedMeta names.env (names.written name)
  return { toNames := names, exports, main, foreign, library, counted, held, asked, initializersIn
           isPlugin := ofPlugin.isSome
           elsewhere := if ofPlugin.isNone then #[] else
             moduleNames.mapIdx fun index _ => if isHeld index || asked[index]! then none else some (markOf names.env index)
           initializers := .ofList initializersIn.flatten.toList
           atStart := (initializersIn.mapIdx fun index own => if isStarted index then own.map (·.1) |>.filter (!isLater ·) else #[]).flatten }

/-- The functions of the host that the runtime declares, and those of C that nobody but a package's library can provide. -/
def takeImports : Emitter Unit := do
  let { foreign, exports, isPlugin, .. } ← read
  -- what a plugin's own library has not may be in one that was loaded before
  let foreign := foreign <|> if isPlugin then some "" else none
  for (name, data) in entriesOf (← read).toNames externAttr do
    if let some (.standard backend symbol) := externalForm data then
      if backend.eraseMacroScopes == wasmBackend then importOf symbol (← declarationOf name) else
      if let some library := foreign then
        if exports.contains symbol || (← heldKey? name).isSome then continue
        if let some declaration := (← read).declaration? name then
          if (foreignRefusal? declaration).isNone then foreignImportOf library symbol declaration

/-- As much stack as a counted program may use by its own count: so little that the stack which the host gives (host/host.c
`WASM_STACK_BYTES`), twice this, is never full first, whatever a processor keeps there. -/
def mostDepth : Nat := 32 * 1024 * 1024
/-- What the host finds the count under. -/
def depthSymbol : String := "depth"

def written (functions : Functions) (function : Function) : Emitter Functions := do
  unless (← read).counted do return functions.add function
  return functions.add (function.counted (← get).types[function.type]!.params.size)

partial def writeParts (done : Functions := {}) : Emitter Functions := do
  match (← get).parts[done.types.size]? with
  | some part => writeParts (← written done (← partCode part))
  | none => return done

def pageBytes : Nat := 0x10000

/-- What the runtime exports for the stacks beside the first (host/host.c). -/
def workerSymbol : String := "wean_worker"

/-- All data in one row from `start` on. -/
def dataFrom (start : Nat) (data : Array Data) : ByteArray :=
  data.foldl (init := .empty) fun row { address, bytes } =>
    (address - start - row.size).fold (init := row) (fun _ _ row => row.push 0) ++ bytes

/-- What a library exports its table under. -/
def tableSymbol : String := "table"

/-- What the index of the library says. -/
def indexOf (bounds : Bounds) (shown : NameSet) (shared : Array (Part × Nat)) : Emitter ByteArray := do
  let { toNames := names, .. } ← read
  let { elementIndex, kept, .. } ← get
  let row (part : Part) (value : Nat) : Option (UInt64 × Nat) := do
    let (name, kind) ← partKey part
    return (mixHash kind (← names.key? name).2, value)
  let modules := names.env.header.moduleNames.mapIdx (fun index module => (module, index)) |>.filter (shown.contains ·.1)
    |>.map fun (module, index) => (hash module, (fingerprintOf names.env index).toNat)
  let elements := elementIndex.toArray.filterMap fun (part, place) => row part place
  let mut constants := #[]
  for (name, { place, .. }) in kept do
    let some entry := row (.constant name) place.offset | refuse s!"{name} is of no module, so no program would find where it is kept"
    constants := constants.push entry
  let write ← Library.write bounds [modules, shared.filterMap fun (part, index) => row part index, elements, constants]
  return (write.run .empty).2

/-- What the program has to give to the ones that are made on it: the functions that they may call, by their numbers. -/
def sharedParts : Emitter (Array (Part × Nat)) := do
  let { imports, parts, .. } ← get
  return parts.zipIdx imports.size |>.filter fun (part, _) =>
    match part with
    | .body name | .constant name => !isOfOneFunction name
    | _ => false

/-- What a plugin gives to others: its modules, their functions, and the places of their constants. -/
def shows : Emitter (Array Wasm.Export × Array (ValueType × Nat × Nat)) := do
  let { toNames := names, asked, .. } ← read
  let { imports, parts, given, kept, .. } ← get
  let shown (part : Part) : Option String := do
    let (module, name) ← shownAs? names part
    if asked[module]! then some name else none
  let mut exports := #[]
  for isOwn in asked, module in 0...asked.size do
    if isOwn then exports := exports.push ⟨markOf names.env module, .number, Start.data.ctorIdx⟩
  for part in parts, index in imports.size...(imports.size + parts.size) do
    if let some name := shown part then exports := exports.push ⟨name, .function, index⟩
  let mut numbers := #[]
  for (name, { place, .. }) in kept do
    if let some name := shown (.constant name) then
      exports := exports.push ⟨placeShownAs name, .number, given.size + numbers.size⟩
      numbers := numbers.push (Start.data.type, Start.data.ctorIdx, place.offset)
  return (exports, numbers)

/-- A program: its module, what it calls that nobody provides, and its index if it is a library. -/
structure Made where
  module : Wasm.Module
  missing : Array String
  index : ByteArray := .empty
  /-- How much memory its static data take. -/
  dataSize : Nat

/-- A plugin puts its tables on top of those that are there, and makes of the program another one, whose marks are no longer those
of the program without it. -/
def joins (program : Program) (value : Landmark → Nat) : Code :=
  let known (landmark : Landmark) : Code := #[Address.constant landmark.address, Address.load 0]
  let join (landmark : Landmark) : Code :=
    let table := (program.own .data (value landmark)).code
    #[table] ++ known landmark ++ #[Address.store tableBelowAt, table, (program.own .table 0).code] ++ Address.ofNumber ++
      #[Address.store placesFromAt, Address.constant landmark.address, table, Address.store 0]
  let mark := known .stamp ++ #[Address.constant 1, Address.operation "rotl", Address.constant (value .stamp), Address.operation "xor"]
  join .functions ++ join .modules ++ #[Address.constant Landmark.stamp.address] ++ mark ++ #[Address.store 0]

/-- Writes the module with the functions of the library that it is said to call; the parts that it does call if they are others. -/
def makeWith (wishes : Wishes) (borrowed : Array Part) : Emitter (Except (Array Part) Made) := do
  let program@{ library, exports, isPlugin, elsewhere, .. } ← read
  let (dataStart, firstElement) := (program.dataStart, program.firstElement)
  -- the runtime's `call_indirect 0` means this one
  discard <| typeIndexOf entryType
  takeImports
  let below ← library.mapM fun { stamp, .. } => importLibrary ⟨stamp, stamp⟩ ⟨#[], #[]⟩
  if isPlugin then
    starts.forM fun start => discard <| give start.symbol start.type
    elsewhere.forM (·.forM fun mark => discard <| give ⟨mark, mark⟩ Start.data.type)
  borrowed.forM (discard <| partIndexOf ·)
  let entries ← if isPlugin then pure none else some <$> return (← partIndexOf .initialize, ← partIndexOf .start)
  let startedModules ← modulesAsked
  let worker ← match library, exports[workerSymbol]? with
    | none, some name => pure #[⟨"worker", .function, ← partIndexOf (.body name)⟩]
    | _, _ => pure #[]
  makeExternalsKnown ((entriesOf (← read).toNames externAttr).map (·.1))
  if wishes.whole || isPlugin then takeAllAsked
  if isPlugin then
    for own in program.initializersIn, isOwn in program.asked do
      if isOwn then for (name, initializer) in own do
        unless initializer.isAnonymous do discard <| partIndexOf (.constant name)
  let functions ← writeParts
  if (← get).borrowed.size != borrowed.size then return .error (← get).borrowed
  let shownModules := match wishes.kind with | .library shown => some shown | _ => none
  let isLibrary := shownModules.isSome
  let known ← tableOf ((← get).known.toArray.filterMap fun (name, place) =>
    if isLibrary then some (hash name, place) else (program.toNames.key? name).map fun (_, key) => (key, place)) (·.functions)
  let modules ← tableOf startedModules (·.modules)
  let state ← get
  let data := dataFrom dataStart state.data
  let bounds := { dataEnd := state.dataEnd, tableEnd := firstElement + state.elements.size, functions := known, modules }
  let heap := (state.dataEnd + 15) / 16 * 16
  let shared ← if isLibrary then sharedParts else pure #[]
  let index ← shownModules.elim (pure .empty) (indexOf bounds · shared)
  let mark := [hash data, hash state.elements, hash state.types, hash index].foldl mixHash (hash functions.code)
  let stamp := Target.width.stampStart ++ toString mark
  let value : Landmark → Nat
    | .heap => heap
    | .functions => known
    | .modules => modules
    | .stamp => mark.toUInt32.toNat
  let numberOfFirst := state.imports.size + functions.types.size
  let type ← typeIndexOf ⟨#[], #[]⟩
  let own (label : String) (body : Code) : String × Function := (label, { type, locals := #[], body })
  -- the first instance brings the data into the memory
  let bring := #[(program.own .data dataStart).code, constant 0, constant data.size, .copyData]
  let begins ← match entries with
    | some (initializers, start) =>
      pure #[own "begin" (bring ++ below.toArray.map .call ++ #[.call initializers]),
        own "first" (landmarks.toArray.flatMap (fun landmark =>
          #[Address.constant landmark.address, Address.constant (value landmark), Address.store 0]) ++ #[.call numberOfFirst, .call start])]
    | none => pure #[own "begin" (bring ++ joins program value)]
  let (elementCount, table) := (constant state.elements.size, program.own .table firstElement)
  let enter := Instruction.growTable elementCount ++ #[table.code, named "i32.ne", .branchIf none #[named "unreachable"] #[],
    table.code, constant 0, elementCount, .copyElements]
  let last := begins ++ if library.isSome then #[own "enter" enter] else #[]
  let (shown, numbers) ← if isPlugin then shows else pure (#[], #[])
  let shares := if isLibrary then
    #[⟨stamp, .function, numberOfFirst⟩, ⟨tableSymbol, .table, 0⟩] ++ shared.map fun (_, index) => ⟨toString index, .function, index⟩ else shown
  let counts := if program.counted then #[⟨depthSymbol, .number, depthNumber⟩] else #[]
  let functions ← last.foldlM (fun functions (_, function) => written functions function) functions
  let module := {
    depth := if program.counted then some mostDepth else none
    types := (← get).types, imports := state.imports, addresses := Address.type, given := state.given, numbers, functions, elements := state.elements
    table := library.map fun { stamp, .. } => { module := stamp, name := tableSymbol, size := library.elim 0 (·.bounds.tableEnd) }
    start := library.map fun _ => numberOfFirst + begins.size
    pages := heap / pageBytes + 1
    exports := #[⟨"memory", .memory, 0⟩, ⟨if isPlugin then "begin" else "_start", .function, numberOfFirst + begins.size - 1⟩] ++ worker ++ counts ++ shares
    data
    names := state.parts.map (·.label) ++ last.map (·.1) |>.mapIdx fun at_ label => (state.imports.size + at_, label) }
  let index := if isLibrary then ((Library.writeText stamp).run .empty).2 ++ index else index
  return .ok { module, index, missing := state.missing, dataSize := state.dataEnd }

/-- What is in the modules `provided` can be asked for by name. A program on a library is written until it is known what it calls of
that, which the first time tells. -/
partial def moduleOf (names : Names) (provided : NameSet) (main : Name) (wishes : Wishes) : IO Made := do
  let program ← programOf names provided main wishes
  let rec make (borrowed : Array Part) : IO Made := do
    match (← ((makeWith wishes borrowed).run program).run { dataEnd := program.dataStart }).1 with
    | .ok made => return made
    | .error borrowed => make borrowed
  make #[]

end Backend
