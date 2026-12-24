import wean.Kernel.Inductive

/-!
Any inductive declaration. A type that occurs inside another family's parameters (`List T` in a constructor of `T`) is
nested. Such a declaration is first made with a copy of `List T` beside `T`, an auxiliary type under `_nested`; what comes
out is translated back to `List T`, checked again, and only that is kept.
-/

namespace Kernel
open Lean (Name)

/-- The parameter counts a Lean `Nat` holds without a big number; of those the kernel reads 32 bits. -/
def smallCounts := 2 ^ 63
def auxiliaryPrefix := `_nested

/-! ### What is refused before anything is computed -/

def startsWith (start name : Name) : Bool :=
  name == start || match name with
    | .anonymous => false
    | .str rest _ | .num rest _ => startsWith start rest

def refuseAuxiliaryNames (types : List StatedType) : KernelM Unit := do
  let isAuxiliary (part : Term) : Bool := match part.form with
    | .constant name _ | .projection name .. => startsWith auxiliaryPrefix name
    | _ => false
  let refuseIn (name : Name) (type : Term) : KernelM Unit := do
    if type.holds isAuxiliary then
      refuse s!"invalid declaration '{name}', it uses the reserved prefix '{auxiliaryPrefix}'"
  for type in types do
    refuseIn type.name type.type
    for constructor in type.constructors do refuseIn constructor.name constructor.type

/-- Every occurrence of a declared type in a constructor's stated type is applied to the declaration's own levels and
parameters. Later checks see the types reduced, and reduction can make a wrong occurrence disappear. -/
partial def refuseUnevenOccurrences (declaration : Declaration) : KernelM Unit :=
  (declaration.constructors.forM fun constructor => walk constructor.type 0).run' {}
where
  /-- `depth` is the count of binders above the term. -/
  walk (term : Term) (depth : Nat) : StateT (Set (Term × Nat)) KernelM Unit := do
    if (← get).contains (term, depth) then return
    modify (·.including (term, depth))
    if let .constant name levels := term.head.form then
      if declaration.names.contains name && term.argumentCount ≤ declaration.count then
        unless levels == declaration.levels && takesParameters term.arguments depth do
          refuse s!"invalid occurrence of datatype '{name}' being declared: it must be applied to the parameters and universe levels of the mutual declaration"
        return
    term.form.fold (pure ()) fun before part under => do before; walk part (depth + under)
  takesParameters (items : Array Term) (depth : Nat) : Bool :=
    items.size == declaration.count && depth ≥ declaration.count &&
      (items.zip (.range items.size)).all fun (item, place) =>
        match item.form with
        | .bound index => index + place + 1 == depth
        | _ => false

/-! ### Nested types replaced by auxiliary ones -/

/-- An auxiliary type, and the application it stands for, in which the parameters are the locals of `Unnested`. -/
structure Auxiliary where
  name : Name
  nested : Term
  deriving Inhabited

/-- The types to declare, the auxiliary ones last. -/
structure Unnested where
  count : Nat
  levels : List Level
  parameters : Array Term
  types : Array StatedType
  auxiliary : Array Auxiliary := #[]
  nextNumber : Nat := 1

abbrev UnnestM := StateT Unnested KernelM

/-- The first binders of a function or a function type opened; `missing` is why it is refused with fewer. -/
def bindersOpened (term : Term) (count : Nat) (missing : String) : KernelM Opened := do
  let mut locals := #[]
  let mut body := term
  for _ in [0:count] do
    let .binder _ label domain inner := body.form | refuse missing
    locals := locals.push (← newLocal (← filled domain locals) label)
    body := inner
  return { locals, result := ← filled body locals }

/-- A type's parameters opened, as many as declared. -/
def parametersOpened (type : Term) (count : Nat) : KernelM Opened := do
  let missing := "invalid inductive datatype declaration, incorrect number of parameters"
  if type.writtenDomains.length < count then refuse missing
  bindersOpened type count missing

/-- The term about some locals said about others. -/
def moved (term : Term) (locals others : Array Term) : KernelM Term := do filled (← closedOver term locals) others

def typeAtLevels (name : Name) (levels : List Level) : KernelM Term := do
  let constant ← constantNamed name
  if constant.parameters.length != levels.length then
    refuse s!"incorrect number of universe levels parameters for '{name}'"
  constant.typeWithLevels levels

def parametersFilled (type : Term) (values : Array Term) : KernelM Term := do
  let mut body := type
  for _ in values do
    let .binder .pi _ _ inner := body.form | refuse "invalid nested inductive datatype, ill-formed declaration"
    body := inner
  filled body values

/-- The family a term applies, if a declared type occurs in its parameters. -/
def nestingFamily? (declared : List Name) (term : Term) : KernelM (Option Family) := do
  let .constant name _ := term.head.form | return none
  unless term.isApply do return none
  let some { form := .family family, .. } ← known? name | return none
  let items := term.arguments
  if family.parameters > items.size then return none
  let given := items.extract 0 family.parameters
  unless given.any (·.names declared) do return none
  if given.any (·.loose > 0) then
    refuse s!"invalid nested inductive datatype '{name}', nested inductive datatypes parameters cannot contain local variables."
  return some family

partial def newAuxiliaryName (name : Name) : UnnestM Name := do
  let number ← modifyGet fun unnested => (unnested.nextNumber, { unnested with nextNumber := unnested.nextNumber + 1 })
  let made := (withOtherStart name .anonymous auxiliaryPrefix).appendIndexAfter number
  if (← constant? made).isSome then newAuxiliaryName name else return made

/-- Copies the family and those declared with it, their parameters filled. -/
def addAuxiliaryTypes (locals : Array Term) (family : Family) (levels : List Level) (values : Array Term) :
    UnnestM Unit := do
  let specialized (name : Name) : KernelM Term := do
    functionOver locals (← parametersFilled (← typeAtLevels name levels) values)
  for name in family.all do
    let copy ← newAuxiliaryName name
    let nested ← moved (← applied (← make (.constant name levels)) values) locals (← get).parameters
    let some facts ← familyNamed? name | refuse s!"'{name}' is no inductive type"
    let type ← specialized name
    -- their types still speak of the family itself: that is replaced when it is their turn
    let constructors ← facts.constructors.mapM fun constructor => do
      return { name := withOtherStart constructor name copy, type := ← specialized constructor : StatedConstructor }
    modify fun unnested => { unnested with
      auxiliary := unnested.auxiliary.push { name := copy, nested }
      types := unnested.types.push { name := copy, type, constructors } }

/-- `I Ds is` with a declared type in `Ds` as `Iaux As is`; none to look inside. -/
def withoutNestedHead? (locals : Array Term) (term : Term) : UnnestM (Option Term) := do
  let some family ← nestingFamily? ((← get).types.toList.map (·.name)) term | return none
  let .constant _ levels := term.head.form | return none
  let items := term.arguments
  let values := items.extract 0 family.parameters
  let nested ← moved (← applied term.head values) locals (← get).parameters
  let standing := (← get).auxiliary.find? (·.nested == nested)
  if standing.isNone then addAuxiliaryTypes locals family levels values
  let some auxiliary := standing <|> (← get).auxiliary.find? (·.nested == nested)
    | refuse "invalid nested inductive datatype, its family is not declared with itself"
  applied (← applied (← make (.constant auxiliary.name (← get).levels)) locals) items family.parameters

def typeWithoutNesting (type : Term) : UnnestM Term := do
  let { locals, result, .. } ← parametersOpened type (← get).count
  functionOver locals (← replaced result fun part _ => withoutNestedHead? locals part)

/-- The types from this place on without nesting; they grow on the way. -/
partial def unnestFrom (place : Nat) : UnnestM Unit := do
  let some type := (← get).types[place]? | return
  let constructors ← type.constructors.mapM fun constructor =>
    return { constructor with type := ← typeWithoutNesting constructor.type }
  modify fun unnested => { unnested with types := unnested.types.set! place { type with constructors } }
  unnestFrom (place + 1)

def withoutNesting (declaration : Declaration) : KernelM Unnested := do
  let first :: _ := declaration.types
    | refuse "invalid empty (mutual) inductive datatype declaration, it must contain at least one inductive type."
  let { locals, .. } ← parametersOpened first.type declaration.count
  let start := { count := declaration.count, levels := declaration.levels, parameters := locals,
                 types := declaration.types.toArray }
  return (← (unnestFrom 0).run start).2

/-! ### And back -/

/-- What was made with the auxiliary types, and the names of the recursors that stay. -/
structure Restoration extends Unnested where
  made : Table Constant
  recursorNames : List (Name × Name)

namespace Restoration

/-- What was made under this name. -/
def madeNamed (restoration : Restoration) (name : Name) : KernelM Constant := do
  let some constant := restoration.made.find? name | refuse s!"failed to restore nested inductive types, no '{name}'"
  return constant

/-- The auxiliary type that has this constructor. -/
def ofConstructor? (restoration : Restoration) (constructor : Name) : Option Auxiliary := do
  let { form := .constructor facts, .. } ← restoration.made.find? constructor | none
  restoration.auxiliary.find? (·.name == facts.family)

/-- The constructor of the nested type that stands behind an auxiliary one's. -/
def constructorOfNested (auxiliary : Auxiliary) (constructor : Name) : KernelM Name := do
  let .constant family _ := auxiliary.nested.head.form
    | refuse "failed to restore nested inductive types, nested occurrence is not an inductive type application"
  return withOtherStart constructor auxiliary.name family

def restoredConstructor (restoration : Restoration) (constructor : Name) : KernelM Name := do
  let some auxiliary := restoration.ofConstructor? constructor
    | refuse s!"failed to restore nested inductive types, '{constructor}' is not a constructor of an auxiliary type"
  constructorOfNested auxiliary constructor

/-- An auxiliary type or its constructor applied, as the nested one applied; none if the term is neither. The parameters
are these locals. -/
def restoredHead? (restoration : Restoration) (locals : Array Term) (term : Term) : KernelM (Option Term) := do
  let .constant name _ := term.head.form | return none
  let items := term.arguments
  let nestedOf (auxiliary : Auxiliary) (what : String) : KernelM Term := do
    if items.size < restoration.count then
      refuse s!"failed to restore nested inductive types, auxiliary {what} is not applied to all parameters"
    moved auxiliary.nested restoration.parameters locals
  let onto (made : Term) := applied made items restoration.count
  if let some auxiliary := restoration.auxiliary.find? (·.name == name) then
    return ← onto (← nestedOf auxiliary "type")
  let some auxiliary := restoration.ofConstructor? name | return none
  let nested ← nestedOf auxiliary "constructor"
  let .constant _ levels := nested.head.form | return none
  let constructor ← make (.constant (← constructorOfNested auxiliary name) levels)
  onto (← applied constructor nested.arguments)

/-- A function or function type over the parameters, with the nested types for the auxiliary ones. -/
def restored (restoration : Restoration) (term : Term) (withRecursors : Bool) : KernelM Term := do
  let { locals, result, .. } ← bindersOpened term restoration.count
    "failed to restore nested inductive types, fewer binders than parameters"
  let changed ← replaced result fun part _ => do
    if withRecursors then
      if let .constant name levels := part.form then
        if let some kept := restoration.recursorNames.lookup name then return ← make (.constant kept levels)
    restoration.restoredHead? locals part
  bindingLocals (if term.isLambda then .lambda else .pi) locals changed

/-- The declared type and its constructors as they stay. -/
def addType (restoration : Restoration) (type : StatedType) (all : List Name) : KernelM Unit := do
  let made ← restoration.madeNamed type.name
  let .family facts := made.form | refuse s!"'{type.name}' is no inductive type"
  addNew { made with form := .family { facts with all } }
  for constructor in type.constructors do
    let made ← restoration.madeNamed constructor.name
    addNew { made with type := ← restoration.restored made.type false }

/-- Gives the name the recursor has now. -/
def addRecursor (restoration : Restoration) (name : Name) (all : List Name) : KernelM Name := do
  let made ← restoration.madeNamed name
  let .recursor facts := made.form | refuse s!"'{name}' is no recursor"
  let kept := restoration.recursorNames.lookup name
  let rules ← facts.rules.mapM fun rule => return { rule with
    constructor := ← if kept.isSome then restoration.restoredConstructor rule.constructor else pure rule.constructor
    value := ← restoration.restored rule.value true }
  let name := kept.getD name
  Kernel.addRecursor name made.parameters (← restoration.restored made.type true) made.safety { facts with rules, all }
  return name

end Restoration

def restoreNesting (unnested : Unnested) (declaration : Declaration) : KernelM Unit := do
  let made ← withdrawAdditions
  forgetFindings
  let firstRecursor := recursorName (declaration.names.headD .anonymous)
  let auxiliaryRecursors := unnested.auxiliary.toList.map (recursorName ·.name)
  let recursorNames := auxiliaryRecursors.mapIdx fun place name => (name, firstRecursor.appendIndexAfter (place + 1))
  let restoration := { unnested with made, recursorNames : Restoration }
  let all := declaration.names
  let mut recursors := []
  for type in declaration.types do
    aside do restoration.addType type all
    recursors := (← aside do restoration.addRecursor (recursorName type.name) all) :: recursors
  for name in auxiliaryRecursors do
    recursors := (← aside do restoration.addRecursor name all) :: recursors
  -- the parameters of a nested type are not in the auxiliary declaration, so nothing has checked them yet
  for auxiliary in unnested.auxiliary do discard <| check auxiliary.nested declaration.levelParameters
  forgetFindings
  for constructor in declaration.constructors do
    discard <| check (← constantNamed constructor.name).type declaration.levelParameters
  let additions := (← get).additions
  renew additions.contains
  for name in recursors.reverse do
    let recursor ← constantNamed name
    recursor.terms.forM fun part => discard <| check part recursor.parameters

/-- Checks the types declared together and adds them, their constructors and their recursors. -/
def declareInductive (declaration : Declaration) : KernelM Unit := do
  modify ({ · with additions := {} })
  try
    refuseAuxiliaryNames declaration.types
    if declaration.count ≥ smallCounts then
      refuse "invalid inductive datatype, number of parameters is too big"
    let declaration := { declaration with count := declaration.count % (mostCount + 1) }
    refuseUnevenOccurrences declaration
    newChecker declaration.safety
    let unnested ← aside do withoutNesting declaration
    aside do addPlainInductive { declaration with types := unnested.types.toList, nested := unnested.auxiliary.size }
    unless unnested.auxiliary.isEmpty do restoreNesting unnested declaration
  catch stop =>
    discard withdrawAdditions
    throw stop

end Kernel
