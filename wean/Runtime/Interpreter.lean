import wean.Runtime.Terms.Shared
import wean.Runtime.Profile
import wean.Runtime.Array
import wean.Runtime.Foreign
import Lean.Compiler.IR.CompilerM
import Lean.Compiler.InitAttr
import Lean.Compiler.ExportAttr
import Lean.Compiler.ExternAttr
import Lean.Compiler.ModPkgExt

/-!
Code that was not there when the program was built: the macros, tactics and commands of the files that a program of Lean
reads, run from their IR (lean/src/library/ir_interpreter.cpp).

What the program itself has compiled is called, by the tables that `Backend/Emit.lean` writes; the rest is interpreted. A
value is held as 64 bits, whatever its type; the types of the IR say what they mean. The variables of a function lie in a
frame, each at its number, and so does the body of each join point, for the IR numbers the two together. A frame grows
with the highest number that is written.
-/

namespace Runtime.Interpreter
open Lean Lean.IR Backend.Layout
open Runtime.Terms (lent placeOf samePlace uncountedCall)

/-! ## What the program has compiled -/

@[extern wasm inline "functions"] opaque compiledFunctions : BaseIO Address
@[extern wasm inline "modules"] opaque compiledModules : BaseIO Address

/-- Of a row in these tables (Backend/Layout.lean): a hash, and what belongs to it. -/
@[inline] def rowBytes : Nat := 16

/-- The address of a value, or 0. The rows are in the order of their keys. -/
partial def findRow (key : UInt64) (low high : Address) : BaseIO Address := do
  if low == high then return 0
  let middle := low + (high - low) / rowBytes.toAddress / 2 * rowBytes.toAddress
  let found ← load64 middle
  if found == key then return middle + 8
  if found < key then findRow key (middle.past rowBytes) high else findRow key low middle

/-- The place that belongs to a hash, if a table has it. -/
partial def findIn (table : Address) (key : UInt64) : BaseIO (Option UInt32) := do
  if table == 0 then return none
  let rows := table.past rowsAt
  let found ← findRow key rows (rows + (← load (table.past rowCountAt)) * rowBytes.toAddress)
  if found != 0 then return some ((← load32 (table.past placesFromAt)) + (← load32 found))
  findIn (← load (table.past tableBelowAt)) key

/-- No place: 0 is no function that is called by its place, and no object. -/
@[inline] def noPlace : UInt32 := 0
@[inline] def nowhere : Address := 0

/-- Where the compiled form of a declaration stands in the table of functions, if it has one: it takes and gives boxed
values and owns its arguments. As in Lean's symbols, what a package declares is not what the library has under that name. -/
def compiledPlace (env : Environment) (name : Name) : BaseIO UInt32 := do
  let name := if Compiler.LCNF.isBoxedName name then name.getPrefix else name
  let functions ← compiledFunctions
  let module? := env.getModuleIdxFor? name
  -- `moduleNames` would make the names of all modules anew
  if let some { module, .. } := module?.bind (env.header.modules[·]?) then
    if let some place ← findIn functions (keyIn module name) then return place
  let isOfPackage := (module?.elim env.getModulePackage? env.getModulePackageByIdx?).isSome
  if isOfPackage then return noPlace
  return (← findIn functions (hash name)).getD noPlace

/-! ## Frames -/

/-- The room of the program's own stack, and that of each other one: as much as a thread of Lean has for all it does. -/
@[inline] def firstFrameRoom : Address := 0x4000000
@[inline] def workerFrameRoom : Address := 0x800000
@[inline] def slotBytes : Address := 8

/-- Where the next frame begins. -/
def nextFrame : BaseIO Address := do
  let known ← load framesAt
  if known != 0 then return known
  let isFirst := (← load (← stackNow)) == 0
  let room := if isFirst then firstFrameRoom else workerFrameRoom
  let first ← extend room
  store framesAt first
  store framesEndAt (first + room)
  return first

/-- Numbers of variables and fields are small. -/
@[inline] def numberOf (number : @& Nat) : Address := smallValue (placeOf number)

@[inline] def slotOf (frame : Address) (index : @& Nat) : Address := frame + numberOf index * slotBytes

def setSlot (frame : Address) (index : @& Nat) (value : UInt64) : BaseIO Unit := do
  let slot := slotOf frame index
  let stop := slot + slotBytes
  if stop > (← load framesAt) then
    if stop > (← load framesEndAt) then stopWith "(interpreter) deep recursion"
    store framesAt stop
  store64 slot value

@[inline] def valueIn (frame : Address) (x : @& VarId) : BaseIO UInt64 := load64 (slotOf frame x.idx)
@[inline] def objectIn (frame : Address) (x : @& VarId) : BaseIO Address := return (← valueIn frame x).toAddress

/-- What does not exist when the program runs may be any value. -/
@[inline] def argumentIn (frame : Address) (value : @& Arg) : BaseIO UInt64 :=
  match value with
  | .var x => valueIn frame x
  | .erased => return nothing.toUInt64

/-! ## Values of each type -/

def boxed (type : @& IRType) (value : UInt64) : BaseIO Address :=
  match type with
  | .uint8 | .uint16 => return small value.toAddress
  | .uint32 => boxWord value.toUInt32
  | .uint64 | .usize | .float => boxLong value
  | .float32 => boxFloat32 (Float32.ofBits value.toUInt32)
  | _ => return value.toAddress

def unboxed (type : @& IRType) (x : Address) : BaseIO UInt64 :=
  match type with
  | .uint8 | .uint16 => return (smallValue x).toUInt64
  | .uint32 => return (← unboxWord x).toUInt64
  | .uint64 | .usize | .float => unboxLong x
  | .float32 => return (← unboxFloat32 x).toBits.toUInt64
  | _ => return x.toUInt64

/-- The value of a box, which is given away. -/
def takenOut (type : @& IRType) (x : Address) : BaseIO UInt64 := do
  let value ← unboxed type x
  if type.isScalar then dropValue x
  return value

def readAt (type : @& IRType) (place : Address) : BaseIO UInt64 :=
  match type with
  | .uint8 => return (← load8 place).toUInt64
  | .uint16 => return (← load16 place).toUInt64
  | .uint64 | .usize | .float => load64 place
  | _ => return (← load32 place).toUInt64

def writeAt (type : @& IRType) (place : Address) (value : UInt64) : BaseIO Unit :=
  match type with
  | .uint8 => store8 place value.toAddress
  | .uint16 => store16 place value.toAddress
  | .uint64 | .usize | .float => store64 place value
  | _ => store32 place value.toUInt32

def literal (type : @& IRType) (value : @& LitVal) : BaseIO UInt64 := do
  match value with
  | .str text =>
    keepValue (placeOf text)
    return (placeOf text).toUInt64
  | .num number =>
    match type with
    | .float => return (Float.ofNat number).toBits
    | .float32 => return (Float32.ofNat number).toBits.toUInt64
    | _ =>
      if type.isScalar then lowLong (placeOf number) else
      -- the compiler counts no owners of a number that is small with 64 bits, so one that is an object here is to last
      if type matches .tagged then markLasting (placeOf number) else keepValue (placeOf number)
      return (placeOf number).toUInt64

/-! ## Declarations -/

structure Symbol where
  declaration : Decl
  /-- Where its compiled form is, if that is to be called. -/
  compiled : UInt32
  deriving Inhabited

/-- The symbols called of late, each at the row that the place of its name tells. A name held here stays where it is, so
the same place means the same name. -/
structure Recent where
  names : Array Name
  symbols : Array Symbol
  deriving Nonempty

/-- A power of 2. -/
def recentRows : Nat := 512

/-- What is known of one environment: its declarations are looked up once, and its constants computed once. The values
are in boxes. -/
structure Session where
  env : Environment
  options : Options
  prefersCompiled : Bool
  symbols : IO.Ref (Std.HashMap Name Symbol)
  recent : IO.Ref Recent
  constants : IO.Ref (Std.HashMap Name NonScalar)
  deriving Nonempty

initialize current : IO.Ref (Option Session) ← IO.mkRef none
/-- The constants that `[init]` declarations gave a value; they last. -/
initialize initialized : IO.Ref (Std.HashMap Name NonScalar) ← IO.mkRef {}

@[extern "lean_ir_find_env_decl"] opaque findDeclaration (env : Environment) (name : Name) : Option Decl
@[extern "lean_ir_find_env_decl_boxed"] opaque findBoxed (env : Environment) (name : Name) : Option Decl

def prefersCompiledOption : Name := `interpreter.prefer_native

initialize
  registerOption prefersCompiledOption
    { name := prefersCompiledOption, defValue := true
      declName := .anonymous
      descr := "(interpreter) whether to use precompiled code where available" }

@[noinline] def Session.new (env : Environment) (options : Options) : BaseIO Session :=
  return { env, options, symbols := ← IO.mkRef {}, constants := ← IO.mkRef {}
           recent := ← IO.mkRef { names := .replicate recentRows .anonymous, symbols := .replicate recentRows default }
           prefersCompiled := options.getBool prefersCompiledOption true }

/-- Runs `name` with what is known of an environment, which is forgotten at the end unless it was known before. -/
@[inline] def within {α : Type} (env : Environment) (options : Options) (name : Name) (use : Session → BaseIO α) :
    BaseIO α := do
  let before ← current.get
  if let some session := before then
    if samePlace session.env env && samePlace session.options options then return ← use session
  let session ← uncountedCall (Session.new env options)
  current.set (some session)
  let result ← Profile.measured "interpretation" options name (use session)
  current.set before
  return result

/-- The declaration that others know by a name of C. -/
def exporter? (env : Environment) (symbol : String) : Option Name :=
  let named := fun (given : Name × Name) => given.2.toString == symbol
  let imported := (List.range env.header.modules.size).findSome? fun index =>
    (exportAttr.ext.getModuleEntries env index).find? named
  (imported <|> (exportAttr.ext.getState env).2.toList.find? named).map (·.1)

/-- The code of a function that is declared here and defined elsewhere in Lean, under the name both give it. -/
def definition? (env : Environment) (name : Name) : Option Decl := do
  findDeclaration env (← exporter? env (← getExternNameFor env `c name))

@[noinline] private def Session.look (session : @& Session) (name : @& Name) : BaseIO (Option Symbol) := do
  if let some known := (← session.symbols.get)[name]? then return some known
  let some declaration := findDeclaration session.env name | return none
  let isWanted := session.prefersCompiled || declaration matches .extern .. || hasInitAttr session.env name
  let compiled ← if isWanted then compiledPlace session.env name else pure noPlace
  let isElsewhere := compiled == noPlace && declaration matches .extern ..
  let symbol := { declaration := if isElsewhere then (definition? session.env name).getD declaration else declaration
                  compiled }
  session.symbols.modify (·.insert name symbol)
  return some symbol

@[inline] def Session.find? (session : @& Session) (name : @& Name) : BaseIO (Option Symbol) :=
  uncountedCall (session.look name)

def unknown (name : Name) : String := s!"(interpreter) unknown declaration '{name}'"

@[noinline] private def Session.enter (session : @& Session) (name : @& Name) (row : Address) : BaseIO Address := do
  let some symbol ← session.look name
    | stopWith (unknown name)
      return nowhere
  session.recent.modify fun { names, symbols } =>
    { names := names.set! row.toNat name, symbols := symbols.set! row.toNat symbol }
  return placeOf symbol

/-- Where the symbol of this name lies, which the session holds to its end. -/
@[inline] def Session.placeOfSymbol (session : @& Session) (name : @& Name) : BaseIO Address := do
  -- objects begin at multiples of 8
  let row := placeOf name >>> 3 &&& (recentRows.toAddress - 1)
  let recent ← fieldOf (placeOf session.recent) 0
  if (← load (arrayPlace (← fieldOf recent 0) row)) == placeOf name then return ← load (arrayPlace (← fieldOf recent 1) row)
  uncountedCall (session.enter name row)

@[noinline] private def Session.lookConstant (session : @& Session) (name : @& Name) : BaseIO (Option NonScalar) := do
  if let some known := (← session.constants.get)[name]? then return some known
  return (← initialized.get)[name]?
@[noinline] private def Session.putConstant (session : @& Session) (name : @& Name) (value : NonScalar) : BaseIO Unit :=
  session.constants.modify (·.insert name value)

/-- The value of a constant that was computed before. -/
@[inline] def Session.knownConstant (session : @& Session) (name : @& Name) : BaseIO (Option NonScalar) :=
  uncountedCall (session.lookConstant name)
@[inline] def Session.keepConstant (session : @& Session) (name : @& Name) (value : NonScalar) : BaseIO Unit :=
  uncountedCall (session.putConstant name value)

/-- Ends the program for a declaration that has no code. -/
def lacking (name : Name) : BaseIO Unit :=
  stopWith s!"Could not find native implementation of external declaration '{name}'"

/-! ## Running -/

/-- Makes the arguments of a call lie where a closure's go. -/
partial def giveArguments (frame : Address) (values : @& Array Arg) (index : Nat) (place : Address) : BaseIO Unit := do
  if h : index < values.size then
    store place (← argumentIn frame values[index]).toAddress
    giveArguments frame values (index + 1) (place.past wordBytes)

/-- The same for a compiled function, which takes boxed values and owns them all. -/
partial def giveBoxed (frame : Address) (params : @& Array Param) (values : @& Array Arg) (index : Nat) (place : Address) :
    BaseIO Unit := do
  if h : index < values.size then
    let param := params[index]!
    let value ← boxed param.ty (← argumentIn frame values[index])
    if param.borrow then keepValue value
    store place value
    giveBoxed frame params values (index + 1) (place.past wordBytes)

partial def setParameters (from_ to : Address) (params : @& Array Param) (values : @& Array Arg) (index : Nat) :
    BaseIO Unit := do
  if h : index < values.size then
    setSlot to params[index]!.x.idx (← argumentIn from_ values[index])
    setParameters from_ to params values (index + 1)

/-- Sets the parameters of the frame's own function or join point, whose values may be among the arguments. -/
partial def resetParameters (frame : Address) (params : @& Array Param) (values : @& Array Arg) (index : Nat) :
    BaseIO Unit := do
  if h : index < values.size then
    let value ← argumentIn frame values[index]
    resetParameters frame params values (index + 1)
    setSlot frame params[index]!.x.idx value

partial def setFields (frame place : Address) (values : @& Array Arg) (index : Nat) : BaseIO Unit := do
  giveArguments frame values index place

partial def releaseFields (field stop : Address) : BaseIO Unit := do
  if field == stop then return
  dropValue (← load field)
  store field nothing
  releaseFields (field.past wordBytes) stop

def construct (frame : Address) (info : @& CtorInfo) (values : @& Array Arg) : BaseIO Address := do
  let scalars := numberOf info.usize * usizeBytes.toAddress + numberOf info.ssize
  let x ← newConstructor (numberOf info.cidx) (numberOf info.size) scalars
  setFields frame (x.past fieldsAt) values 0
  return x

@[extern wasm inline "place wean_interpret"] opaque interpreterPlace : BaseIO UInt32

/-- What a closure of an interpreted function holds before its arguments: environment, options and declaration. -/
@[inline] def heldByClosure : Nat := 3

def newInterpreted (session : @& Session) (declaration : @& Decl) (fixed : Address) : BaseIO Address := do
  let arity := declaration.params.size.toAddress
  let x ← newClosure (← interpreterPlace) (arity.past heldByClosure) (fixed.past heldByClosure)
  let hold (index value : Address) : BaseIO Unit := do
    keepValue value
    store ((x + word index).past closureValuesAt) value
  hold 0 (placeOf session.env)
  hold 1 (placeOf session.options)
  hold 2 (placeOf declaration)
  return x

/-- The number a `case` looks at. -/
def caseTag (type : @& IRType) (value : UInt64) : BaseIO Address :=
  let x := value.toAddress
  if type.isScalar then return x else if isSmall x then return smallValue x else tagOf x

partial def chosen (alternatives : @& Array Alt) (tag : Address) (index : Nat) : BaseIO Address := do
  if h : index < alternatives.size then
    match alternatives[index] with
    | .default body => return placeOf body
    | .ctor info body => if numberOf info.cidx == tag then return placeOf body else chosen alternatives tag (index + 1)
  else
    stopWith "(interpreter) incomplete case"
    return 0

/-! What the environment or the session holds is lent by its place to the functions below, so that no step counts its
owners. -/

@[extern "wean_call_symbol"] opaque callSymbolAt (session : @& Session) (symbol frame : Address) (values : @& Array Arg) :
  BaseIO UInt64
@[extern "wean_walk_body"] opaque walkAt (session : @& Session) (name : @& Name) (frame : Address)
  (params : @& Array Param) (start body : Address) : BaseIO Address

mutual

partial def Session.constant (session : @& Session) (name : @& Name) (type : @& IRType) : BaseIO UInt64 := do
  if let some known ← session.knownConstant name then return ← unboxed type (placeOf known)
  let symbol : Symbol ← lent (← session.placeOfSymbol name)
  if symbol.compiled != noPlace then return ← takenOut type (← callAt argumentsAt.toAddress symbol.compiled)
  let .fdecl (body := body) .. := symbol.declaration
    | lacking name
      return 0
  if (getRegularInitFnNameFor? session.env name).isSome then
    stopWith s!"cannot evaluate `[init]` declaration '{name}' in the same module"
  let frame ← nextFrame
  let value ← session.runWhole name frame #[] body
  store framesAt frame
  let kept ← boxed type value
  session.keepConstant name (← valueNow kept)
  return value

partial def Session.callSymbol (session : @& Session) (symbol : @& Symbol) (frame : Address) (values : @& Array Arg) :
    BaseIO UInt64 := do
  if symbol.compiled != noPlace then
    giveBoxed frame symbol.declaration.params values 0 argumentsAt.toAddress
    return ← takenOut symbol.declaration.resultType (← callAt argumentsAt.toAddress symbol.compiled)
  match symbol.declaration with
  | .fdecl name params _ body _ =>
    let next ← nextFrame
    setParameters frame next params values 0
    let value ← session.runWhole name next params body
    store framesAt next
    return value
  | .extern name params type data =>
    let some function ← Foreign.function? data
      | lacking name
        return 0
    let given ← (params.zip values).filterMapM fun (param, value) => do
      unless Backend.exists? param.ty do return none
      return some (param.ty, ← argumentIn frame value)
    Foreign.call name function given type

partial def Session.evaluate (session : @& Session) (frame : Address) (type : @& IRType) (value : @& IR.Expr) :
    BaseIO UInt64 := do
  let object (x : @& VarId) : BaseIO Address := objectIn frame x
  match value with
  | .ctor info values =>
    if type.isScalar then return (numberOf info.cidx).toUInt64
    if info.isRef then return (← construct frame info values).toUInt64
    return (small (numberOf info.cidx)).toUInt64
  | .reset count x =>
    let x ← object x
    if ← isExclusive x then
      releaseFields (x.past fieldsAt) (fieldPlace x (numberOf count))
      return x.toUInt64
    drop x
    return nothing.toUInt64
  | .reuse x info retags values =>
    let x ← object x
    if isSmall x then return (← construct frame info values).toUInt64
    if retags then store8 (x.past tagAt) (numberOf info.cidx)
    setFields frame (x.past fieldsAt) values 0
    return x.toUInt64
  | .proj index x => return (← fieldOf (← object x) (numberOf index)).toUInt64
  | .uproj index x => do load64 (← scalarPlace (← object x) (numberOf index))
  | .sproj words offset x => do readAt type ((← scalarPlace (← object x) (numberOf words)) + numberOf offset)
  | .fap name values => if values.isEmpty then session.constant name type else callSymbolAt session (← session.placeOfSymbol name) frame values
  | .pap name values =>
    let symbol : Symbol ← lent (← session.placeOfSymbol name)
    let fixed := values.size.toAddress
    let (x, held) ← if symbol.compiled != noPlace
      then pure (← newClosure symbol.compiled symbol.declaration.params.size.toAddress fixed, 0)
      else pure (← newInterpreted session symbol.declaration fixed, heldByClosure)
    giveArguments frame values 0 ((x + word held.toAddress).past closureValuesAt)
    return x.toUInt64
  | .ap f values =>
    giveArguments frame values 0 argumentsAt.toAddress
    return (← apply (← object f) values.size.toAddress).toUInt64
  | .box type x => return (← boxed type (← valueIn frame x)).toUInt64
  | .unbox x => unboxed type (← object x)
  | .lit value => literal type value
  | .isShared x => return if ← isExclusive (← object x) then 0 else 1

/-- Walks a body to where it leaves its own line, and gives the place where it goes on; or `nowhere` when the function ends,
its result at `resultAt`. `start` is the function's own body. -/
partial def Session.walk (session : @& Session) (name : @& Name) (frame : Address) (params : @& Array Param)
    (start : Address) (body : @& FnBody) : BaseIO Address := do
  let next (rest : @& FnBody) : BaseIO Address := session.walk name frame params start rest
  match body with
  | .vdecl x type value rest =>
    if let (.fap callee values, .ret (.var y)) := (value, rest) then
      if x == y && !values.isEmpty && callee == name then
        resetParameters frame params values 0
        return start
    let value ← session.evaluate frame type value
    setSlot frame x.idx value
    next rest
  | .jdecl join _ _ rest =>
    setSlot frame join.idx (placeOf body).toUInt64
    next rest
  | .set x index value rest =>
    store (fieldPlace (← objectIn frame x) (numberOf index)) (← argumentIn frame value).toAddress
    next rest
  | .setTag x tag rest =>
    store8 ((← objectIn frame x).past tagAt) (numberOf tag)
    next rest
  | .uset x index value rest =>
    store64 (← scalarPlace (← objectIn frame x) (numberOf index)) (← valueIn frame value)
    next rest
  | .sset x words offset value type rest =>
    writeAt type ((← scalarPlace (← objectIn frame x) (numberOf words)) + numberOf offset) (← valueIn frame value)
    next rest
  | .inc x count _ _ rest =>
    keepValueMany (← objectIn frame x) (numberOf count)
    next rest
  | .dec x _ _ _ rest =>
    dropValue (← objectIn frame x)
    next rest
  | .del x rest =>
    releaseValue (← objectIn frame x)
    next rest
  | .case _ x type alternatives =>
    chosen alternatives (← caseTag type (← valueIn frame x)) 0
  | .ret value =>
    store64 resultAt (← argumentIn frame value)
    return nowhere
  | .jmp join values =>
    let .jdecl _ joinParams body _ := (← lent (← load64 (slotOf frame join.idx)).toAddress : FnBody)
      | stopWith "(interpreter) a jump to no join point"
        return nowhere
    resetParameters frame joinParams values 0
    return placeOf body
  | .unreachable =>
    stopWith "(interpreter) unreachable code"
    return nowhere

partial def Session.run (session : @& Session) (name : @& Name) (frame : Address) (params : @& Array Param)
    (start place : Address) : BaseIO UInt64 := do
  let place ← walkAt session name frame params start place
  if place == nowhere then load64 resultAt else session.run name frame params start place

/-- Runs a function's whole body. -/
partial def Session.runWhole (session : @& Session) (name : @& Name) (frame : Address) (params : @& Array Param)
    (body : @& FnBody) : BaseIO UInt64 :=
  session.run name frame params (placeOf body) (placeOf body)

end

-- named after they are compiled, for an exported function is to borrow nothing, as far as Lean's own backend goes
attribute [export wean_call_symbol] Session.callSymbol
attribute [export wean_walk_body] Session.walk

/-! ## From outside -/

partial def takeParameters (frame place : Address) (params : @& Array Param) (index : Nat) : BaseIO Unit := do
  if h : index < params.size then
    setSlot frame params[index].x.idx (← load place).toUInt64
    takeParameters frame (place.past wordBytes) params (index + 1)

/-- What a closure of an interpreted function calls. -/
@[export wean_interpret]
unsafe def interpret (arguments : Address) : BaseIO Address := do
  let env : Environment ← valueNow (← load arguments)
  let options : Options ← valueNow (← load (arguments + word 1))
  let declaration : Decl ← valueNow (← load (arguments + word 2))
  let .fdecl name params _ body _ := declaration
    | lacking declaration.name
      return 0
  let frame ← nextFrame
  takeParameters frame (arguments + word heldByClosure.toAddress) params 0
  let value ← within env options name fun session => session.runWhole name frame params body
  store framesAt frame
  return value.toAddress

/-- The value of a constant, or a function as a closure; `none` if there is no such declaration. -/
def Session.valueOf (session : @& Session) (name : @& Name) : BaseIO (Option Address) := do
  let some { declaration, compiled } ← session.find? name | return none
  if declaration.params.isEmpty then
    let type := declaration.resultType
    let x ← boxed type (← session.constant name type)
    unless type.isScalar do keepValue x
    return some x
  if compiled != noPlace then return some (← newClosure compiled declaration.params.size.toAddress 0)
  return some (← newInterpreted session ((findBoxed session.env declaration.name).getD declaration) 0)

@[export lean_eval_const]
unsafe def evalConst (env options name : Address) : BaseIO (Except String NonScalar) := do
  let (env, options, name) := (← lent env, ← lent options, (← lent name : Name))
  if let some lacks := getSorryDep env name then
    return .error s!"cannot evaluate code because '{lacks}' uses 'sorry' and/or contains errors"
  within env options name fun session => do
    let some x ← session.valueOf name | return .error (unknown name)
    return .ok (← valueNow x)

/-- Runs an action by its name and gives its result as it is, which may be an error. -/
def Session.runNamed (session : @& Session) (name : @& Name) (arguments : BaseIO Address) : BaseIO Address := do
  let some action ← session.valueOf name
    | stopWith (unknown name)
      return 0
  apply action (← arguments)

def givesError (result : Address) : BaseIO Bool := return (← tagOf result) != 0

/-- Runs the action that gives a constant its value. The result is the action's own error, or nothing. -/
@[export lean_run_init]
unsafe def runInit (env options constant action : Address) : BaseIO Address := do
  let result ← within (← lent env) (← lent options) (← lent action) fun session => do
    session.runNamed (← lent action) do
      store argumentsAt.toAddress nothing
      return 1
  if ← givesError result then return result
  let value ← fieldOf result 0
  markLasting value
  let name : Name ← lent constant
  if (← compiledPlace (← lent env) name) != noPlace then stopWith s!"'{name}' is compiled, but not initialized"
  initialized.modify (·.insert name (← valueNow value))
  drop result
  newWith 0 nothing

def moduleRow (symbol : Address) : BaseIO (Option UInt32) := do
  findIn (← compiledModules) (hash (← (lent symbol : BaseIO String)))

/-- Whether the program, or a plugin, has compiled the module of this initializer. -/
@[export wean_has_module]
def hasModule (symbol : Address) : BaseIO Bool := return (← moduleRow symbol).isSome

/-- Whether a module is compiled. The start has initialized the program's own; the initializer of a plugin's is called, which runs once. -/
@[export lean_run_mod_init_core]
def runModuleInitializer (symbol : Address) : IO Bool := do
  let some place ← moduleRow symbol | return false
  if place != noPlace then
    let result ← callAt 0 place
    if ← givesError result then
      let error : IO.Error ← lent (← fieldOf result 0)
      drop result
      throw error
    drop result
  return true

@[export lean_eval_main]
unsafe def runMain (env options arguments : Address) : BaseIO UInt32 := do
  let env : Environment ← lent env
  let result ← within env (← lent options) `main fun session => do
    let takesArguments := (findDeclaration env `main).any (·.params.size == 2)
    session.runNamed `main do
      if takesArguments then keepValue arguments
      store argumentsAt.toAddress (if takesArguments then arguments else nothing)
      store (argumentsAt.toAddress.past wordBytes) nothing
      return if takesArguments then 2 else 1
  let value ← fieldOf result 0
  if ← givesError result then
    complain s!"uncaught exception: {(← lent value : IO.Error)}"
    return 1
  -- a unit is the small number zero
  return (← unboxWord value)

end Runtime.Interpreter
