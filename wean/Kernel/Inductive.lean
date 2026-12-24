import wean.Kernel.Declare

/-!
Inductive declarations of which no type is nested: checked, and their constructors and recursors made
(lean/src/kernel/inductive.cpp), in the order of Lean's kernel. Nested.lean brings any other declaration to this form.
-/

namespace Kernel
open Lean (Name)

structure StatedConstructor where
  name : Name
  type : Term

structure StatedType where
  name : Name
  type : Term
  constructors : List StatedConstructor
  deriving Inhabited

/-- Types declared together. `count`: the parameters they share, the first binders of each. `nested`: how many of the types
stand for nested ones. -/
structure Declaration where
  levelParameters : List Name
  count : Nat
  types : List StatedType
  safety : Safety := .safe
  nested : Nat := 0

namespace Declaration
def levels (declaration : Declaration) : List Level := declaration.levelParameters.map .parameter
def names (declaration : Declaration) : List Name := declaration.types.map (·.name)
def constructors (declaration : Declaration) : List StatedConstructor := declaration.types.flatMap (·.constructors)
end Declaration

/-- Whether one of these constants occurs in the term. -/
def Term.names (term : Term) (constants : List Name) : Bool :=
  term.holds fun part => match part.form with
    | .constant name _ => constants.contains name
    | _ => false

/-! ### What is added -/

def addNew (constant : Constant) : KernelM Unit := do
  refuseTwice constant.name
  addConstant constant
  modify fun state => { state with additions := state.additions.add constant }

/-- Takes back what was added, and gives it. -/
def withdrawAdditions : KernelM (Table Constant) := do
  let additions := (← get).additions
  withdrawConstants additions.contains
  modify ({ · with additions := {} })
  return additions

/-! ### Names -/

def recursorName (type : Name) : Name := .str type "rec"

/-- The name with `start` at its start replaced; a name that doesn't start with it stays. -/
def withOtherStart (name start other : Name) : Name :=
  if name == start then other else
  match name with
  | .anonymous => .anonymous
  | .str rest word => .str (withOtherStart rest start other) word
  | .num rest number => .num (withOtherStart rest start other) number

/-! ### Function types opened: a local for each binder -/

/-- What marks a binder's type for the elaborator, with its count of arguments: the first argument is the type meant. -/
def typeAnnotations := [(`outParam, 1), (`semiOutParam, 1), (`optParam, 2), (`autoParam, 2)]

/-- The type an annotated type means. -/
partial def withoutAnnotations (type : Term) : Term :=
  match type.head.form with
  | .constant name _ =>
    if typeAnnotations.contains (name, type.argumentCount) then withoutAnnotations type.arguments[0]! else type
  | _ => type

def plainLocal (type : Term) (label : Label) : KernelM Term := newLocal (withoutAnnotations type) label

/-- The locals of all binders, the domain each binder states, and what the function gives. -/
structure Opened where
  locals : Array Term := #[]
  domains : Array Term := #[]
  result : Term
  deriving Inhabited

/-- Opened as far as it is written, the first binders by the locals given. -/
def opened (type : Term) (given : Array Term := #[]) : KernelM Opened := do
  let mut locals := #[]
  let mut domains := #[]
  let mut body := type
  repeat
    let .binder .pi label domain inner := body.form | break
    let domain ← filled domain locals
    domains := domains.push domain
    locals := locals.push (← match given[locals.size]? with
      | some known => pure known
      | none => plainLocal domain label)
    body := inner
  return { locals, domains, result := ← filled body locals }

/-- Opened as far as it reduces to a function type; `compared`: the given locals have to be of the types stated. -/
partial def openedReduced (type : Term) (given : Array Term := #[]) (compared := false) : KernelM Opened := do
  go { result := ← afresh (whnf type) }
where
  go (shape : Opened) : KernelM Opened := do
    let .binder .pi label domain body := shape.result.form | return shape
    let field ← match given[shape.locals.size]? with
      | none => plainLocal domain label
      | some known =>
        if compared then
          unless ← afresh (isSame domain (← localOf known).type) do refuse "parameters of all inductive datatypes must match"
        pure known
    let result ← afresh (whnf (← filledWith body field))
    go { locals := shape.locals.push field, domains := shape.domains.push domain, result }

/-! ### The types -/

/-- A declared type, its constant with the declaration's levels, and the count of its indices. -/
structure Declared extends StatedType where
  constant : Term
  indices : Nat
  deriving Inhabited

/-- A declaration whose types are checked. The parameters are locals. -/
structure Block extends Declaration where
  parameters : Array Term := #[]
  resultLevel : Level := .zero
  declared : Array Declared := #[]

/-- An application of the declared type of that place, to the parameters and these indices. -/
structure Occurrence where
  place : Nat
  indices : Array Term
  deriving Inhabited

def checkedTypes (declaration : Declaration) : KernelM Block := do
  let mut block := { declaration with }
  for type in declaration.types do
    let isFirst := block.declared.isEmpty
    refuseTwice type.name
    refuseTwice (recursorName type.name)
    discard <| afresh <| check type.type declaration.levelParameters
    let shape ← openedReduced type.type block.parameters (compared := !isFirst)
    if shape.locals.size < declaration.count then
      refuse "number of parameters mismatch in inductive datatype declaration"
    let level ← ensureSort shape.result shape.result
    if isFirst then
      block := { block with parameters := shape.locals.extract 0 declaration.count, resultLevel := level }
    unless level.same block.resultLevel do refuse "mutually inductive types must live in the same universe"
    let constant ← make (.constant type.name declaration.levels)
    let indices := shape.locals.size - declaration.count
    block := { block with declared := block.declared.push { type with constant, indices } }
  return block

def Block.declareTypes (block : Block) : KernelM Unit := do
  let own := (block.constructors.flatMap (·.type.writtenDomains)).filter (·.names block.names)
  let reflexive := own.any (·.form matches .binder .pi ..)
  for type in block.declared do
    let constructors := type.constructors.map (·.name)
    let facts := { parameters := block.count, indices := type.indices, constructors, recursive := !own.isEmpty,
                   reflexive, nested := block.nested, all := block.names }
    addNew { name := type.name, parameters := block.levelParameters, type := type.type, form := .family facts,
             safety := block.safety }

/-! ### The constructors -/

/-- The term as the declared type of a place, applied to the parameters and to indices in which no declared type occurs. -/
def Block.occurrence? (block : Block) (term : Term) : Option Occurrence := do
  let place ← block.declared.findIdx? (·.constant == term.head)
  let items := term.arguments
  let indices := items.extract block.count
  guard (items.size == block.count + block.declared[place]!.indices)
  guard (items.extract 0 block.count == block.parameters)
  guard (!indices.any (·.names block.names))
  return { place, indices }

/-- A declared type may be what a field's function gives, never what it takes. `place` counts from 1. -/
partial def Block.refuseNegative (block : Block) (domain : Term) (constructor : Name) (place : Nat) : KernelM Unit := do
  let type ← afresh (whnf domain)
  unless type.names block.names do return
  let .binder .pi label domain body := type.form |
    if (block.occurrence? type).isNone then
      refuse s!"arg #{place} of '{constructor}' contains a non valid occurrence of the datatypes being declared"
  if domain.names block.names then
    refuse s!"arg #{place} of '{constructor}' has a non positive occurrence of the datatypes being declared"
  block.refuseNegative (← filledWith body (← plainLocal domain label)) constructor place

def Block.checkConstructor (block : Block) (constructor : StatedConstructor) (typePlace : Nat) : KernelM Unit := do
  let name := constructor.name
  refuseTwice name
  discard <| afresh <| check constructor.type block.levelParameters
  let shape ← opened constructor.type block.parameters
  for domain in shape.domains, place in [0:shape.domains.size] do
    match block.parameters[place]? with
    | some parameter =>
      unless ← afresh (isSame domain (← localOf parameter).type) do
        refuse s!"arg #{place + 1} of '{name}' does not match inductive datatypes parameters'"
    | none =>
      let level ← afresh (sortOf domain)
      unless block.resultLevel.isAtLeast level || block.resultLevel.isZero do
        refuse s!"universe level of type_of(arg #{place + 1}) of '{name}' is too big for the corresponding inductive datatype"
      if block.safety != .unsafe_ then block.refuseNegative domain name (place + 1)
  unless (block.occurrence? shape.result).any (·.place == typePlace) do refuse s!"invalid return type for '{name}'"

def Block.checkConstructors (block : Block) : KernelM Unit := do
  for type in block.types, place in [0:block.types.length] do
    let mut found := []
    for constructor in type.constructors do
      if found.contains constructor.name then refuse s!"duplicate constructor name '{constructor.name}'"
      found := constructor.name :: found
      block.checkConstructor constructor place

def Block.declareConstructors (block : Block) : KernelM Unit := do
  for type in block.types do
    for constructor in type.constructors, place in [0:type.constructors.length] do
      let fields := constructor.type.writtenDomains.length - block.count
      addNew { name := constructor.name, parameters := block.levelParameters, type := constructor.type,
               form := .constructor { family := type.name, place, parameters := block.count, fields },
               safety := block.safety }

/-! ### What a recursor may give -/

/-- Whether the recursor gives proofs only: of a proposition, unless it has no constructor, or a single one that tells
nothing its type doesn't: each field is a proof or stands itself among the result's arguments. -/
def Block.onlyProves (block : Block) : KernelM Bool := do
  if block.resultLevel.isNotZero then return false
  let [type] := block.types | return true
  match type.constructors with
  | [] => return false
  | [constructor] =>
    let shape ← opened constructor.type
    let told := shape.result.arguments
    let mut untold := false
    for field in shape.locals.extract block.count, domain in shape.domains.extract block.count do
      if !(← afresh (sortOf domain)).isZero && !told.contains field then untold := true
    return untold
  | _ => return true

/-- A proposition of one constructor without fields: its only value is known by the type. -/
def Block.isKnownByType (block : Block) : Bool :=
  match block.types with
  | [{ constructors := [constructor], .. }] =>
    block.resultLevel.isZero && constructor.type.writtenDomains.length ≤ block.count
  | _ => false

partial def newLevelName (taken : List Name) : Name :=
  let rec free (name : Name) (number : Nat) : Name :=
    if taken.contains name then free (Name.appendIndexAfter `u number) (number + 1) else name
  free `u 1

/-! ### The recursors' parts -/

/-- What takes apart the values of one declared type. -/
structure Elimination where
  motive : Term
  indices : Array Term
  major : Term
  deriving Inhabited

/-- A field that holds a value of a declared type, or a function to one with these arguments. -/
structure RecursiveField where
  field : Term
  arguments : Array Term
  occurrence : Occurrence

/-- What a recursor does for one constructor. -/
structure Case where
  constructor : Name
  fields : Array Term
  recursiveFields : Array RecursiveField
  result : Occurrence
  minor : Term
  /-- The steps that it took to find the recursive fields. -/
  steps : Nat

/-- `level`: a parameter of the recursors' own for the sort their motives give; none where they give proofs only. -/
structure Recursors extends Block where
  level : Option Name
  eliminations : Array Elimination := #[]
  /-- By the place of their type. -/
  cases : Array (Array Case) := #[]

namespace Recursors

/-- The level parameters of each recursor. -/
def allLevelParameters (recursors : Recursors) : List Name := recursors.level.toList ++ recursors.levelParameters

def addElimination (recursors : Recursors) (type : Declared) : KernelM Recursors := do
  let shape ← openedReduced type.type recursors.parameters
  let indices := shape.locals.extract recursors.count
  let major ← plainLocal (← applied (← applied type.constant recursors.parameters) indices) `t
  let result ← make (.sort (recursors.level.elim .zero .parameter))
  let name := if recursors.types.length > 1 then Name.appendIndexAfter `motive (recursors.eliminations.size + 1) else `motive
  let motive ← plainLocal (← functionOver (indices.push major) result) name
  return { recursors with eliminations := recursors.eliminations.push { motive, indices, major } }

def recursiveField? (recursors : Recursors) (field domain : Term) : KernelM (Option RecursiveField) := do
  if (recursors.occurrence? (← openedReduced domain).result).isNone then return none
  let shape ← openedReduced (← afresh (infer field))
  let some occurrence := recursors.occurrence? shape.result | refuse "an application of a declared type expected"
  return some { field, arguments := shape.locals, occurrence }

def motiveFor (recursors : Recursors) (occurrence : Occurrence) (value : Term) : KernelM Term := do
  apply (← applied recursors.eliminations[occurrence.place]!.motive occurrence.indices) value

/-- What is known of the values that the function in a recursive field gives. -/
def hypothesis (recursors : Recursors) (recursive : RecursiveField) : KernelM Term := do
  let { field, arguments, occurrence } := recursive
  let type ← functionOver arguments (← recursors.motiveFor occurrence (← applied field arguments))
  plainLocal type ((← localOf field).label.name.appendAfter "_ih")

def constructed (recursors : Recursors) (constructor : Name) (fields : Array Term) : KernelM Term := do
  applied (← applied (← make (.constant constructor recursors.levels)) recursors.parameters) fields

def caseOf (recursors : Recursors) (type : StatedType) (constructor : StatedConstructor) : KernelM Case := do
  let shape ← opened constructor.type recursors.parameters
  let fields := shape.locals.extract recursors.count
  let before := (← get).steps
  let recursiveFields ← (fields.zip (shape.domains.extract recursors.count)).filterMapM fun (field, domain) =>
    recursors.recursiveField? field domain
  let steps := (← get).steps - before
  let some result := recursors.occurrence? shape.result | refuse "an application of a declared type expected"
  let hypotheses ← recursiveFields.mapM recursors.hypothesis
  let given ← recursors.motiveFor result (← recursors.constructed constructor.name fields)
  let minor ← plainLocal (← functionOver (fields ++ hypotheses) given)
    (withOtherStart constructor.name type.name .anonymous)
  return { constructor := constructor.name, fields, recursiveFields, result, minor, steps }

/-! ### The recursors -/

/-- The function type with each argument given implicitly that a later explicit one's type tells. -/
partial def _root_.Kernel.withImplicit (type : Term) : KernelM Term := do
  let .binder .pi label domain body := type.form | return type
  let body ← withImplicit body
  let isTold := label.manner == .explicit && body.tells 0
  make (.binder .pi (if isTold then { label with manner := .implicit } else label) domain body)

/-- What all recursors of the declaration take first. -/
def shared (recursors : Recursors) : Array Term :=
  recursors.parameters ++ recursors.eliminations.map (·.motive) ++ recursors.cases.flatten.map (·.minor)

def appliedTo (recursors : Recursors) (occurrence : Occurrence) (value : Term) : KernelM Term := do
  let name := recursorName recursors.declared[occurrence.place]!.name
  let recursor ← make (.constant name (recursors.allLevelParameters.map .parameter))
  apply (← applied (← applied recursor recursors.shared) occurrence.indices) value

def ruleOf (recursors : Recursors) (case : Case) : KernelM Rule := do
  -- Lean's kernel looks for the recursive fields again
  beat case.steps
  let recursions ← case.recursiveFields.mapM fun { field, arguments, occurrence } => do
    bindingLocals .lambda arguments (← recursors.appliedTo occurrence (← applied field arguments))
  let value ← applied (← applied case.minor case.fields) recursions
  return { constructor := case.constructor, fields := case.fields.size,
           value := ← bindingLocals .lambda (recursors.shared ++ case.fields) value }

end Recursors

/-- What is said of a recursor of this type, with the family that the type says it takes apart. -/
def Recursor.ofType (facts : Recursor) (type : Term) : KernelM ConstantForm := do
  let mut rest := type
  for _ in [0:facts.majorPlace] do
    if let .binder _ _ _ body := rest.form then rest := body
  let .binder _ _ domain _ := rest.form | refuse "a recursor takes nothing apart"
  let .constant family _ := domain.head.form | refuse "a recursor takes nothing apart"
  return .recursor { facts with family }

def addRecursor (name : Name) (parameters : List Name) (type : Term) (safety : Safety) (facts : Recursor) :
    KernelM Unit := do
  addNew { name, parameters, type, safety, form := ← facts.ofType type }

namespace Recursors

def declare (recursors : Recursors) : KernelM Unit := do
  for elimination in recursors.eliminations, cases in recursors.cases, place in [0:recursors.eliminations.size] do
    let { indices, major, .. } := elimination
    let name := recursorName recursors.declared[place]!.name
    let result ← recursors.motiveFor { place, indices } major
    let type ← withImplicit (← functionOver (recursors.shared ++ indices.push major) result)
    addRecursor name recursors.allLevelParameters type recursors.safety
      { family := .anonymous, parameters := recursors.count, indices := indices.size,
        motives := recursors.eliminations.size, minors := recursors.cases.flatten.size,
        rules := (← cases.mapM recursors.ruleOf).toList, byTypeAlone := recursors.isKnownByType,
        all := recursors.names }

/-- Each recursor's type is one, and each of its rules gives what that type says. -/
def check (recursors : Recursors) : KernelM Unit := do
  let additions := (← get).additions
  renew additions.contains
  for type in recursors.declared, cases in recursors.cases, place in [0:recursors.cases.size] do
    discard <| afresh <| Kernel.check (← constantNamed (recursorName type.name)).type recursors.allLevelParameters
    for case in cases do
      forgetFindings
      let value ← recursors.constructed case.constructor case.fields
      let before ← recursors.appliedTo { place, indices := case.result.indices } value
      let expected ← infer before
      unless ← isSame (← infer (← whnf before)) expected do
        refuse s!"generated recursor computation rule for '{case.constructor}' is not type-preserving"
  renew fun _ => false

end Recursors

def addPlainInductive (declaration : Declaration) : KernelM Unit := do
  refuseRepeatedLevels declaration.levelParameters
  let block ← checkedTypes declaration
  block.declareTypes
  block.checkConstructors
  block.declareConstructors
  let level := if ← block.onlyProves then none else some (newLevelName block.levelParameters)
  let mut recursors : Recursors := { block with level }
  for type in block.declared do
    recursors ← recursors.addElimination type
  for type in block.types do
    let cases ← type.constructors.toArray.mapM (recursors.caseOf type)
    recursors := { recursors with cases := recursors.cases.push cases }
  recursors.declare
  recursors.check

end Kernel
