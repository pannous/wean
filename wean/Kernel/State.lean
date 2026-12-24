import wean.Kernel.Terms

/-!
What the kernel knows: the constants declared so far (lean/src/kernel/declaration.h, environment.h), the terms, and the
state of one declaration's check.
-/

namespace Kernel
open Lean (Name)

/-! ### Constants -/

inductive Safety where
  | safe | partial_ | unsafe_
  deriving BEq

def Safety.of (isUnsafe : Bool) : Safety := if isUnsafe then .unsafe_ else .safe

/-- How willingly a definition is unfolded, the least willing first: of two different ones the more willing goes first. -/
inductive Hint where
  | last
  | height (value : Nat)
  | first
  deriving Ord

/-- What is known of an inductive type; counts are of binders in its type. `all`: the types declared together. -/
structure Family where
  parameters : Nat
  indices : Nat
  constructors : List Name
  recursive : Bool
  reflexive : Bool
  nested : Nat
  all : List Name

structure Constructor where
  family : Name
  place : Nat
  parameters : Nat
  fields : Nat

structure Rule where
  constructor : Name
  fields : Nat
  value : Term

structure Recursor where
  /-- The type of the argument it takes apart; a nested type's recursors take apart types declared elsewhere. -/
  family : Name
  parameters : Nat
  indices : Nat
  motives : Nat
  minors : Nat
  rules : List Rule
  /-- Whether the argument it takes apart is known by its type alone (Lean's `k`). -/
  byTypeAlone : Bool
  all : List Name

/-- The place of the recursor's argument that it takes apart. -/
def Recursor.majorPlace (recursor : Recursor) : Nat :=
  recursor.parameters + recursor.motives + recursor.minors + recursor.indices

/-- `value`: none for a constant found outside, where it is read when the constant is first unfolded (`valueOf`), as most
never are. -/
inductive ConstantForm where
  /-- An `axiom`. -/
  | assumption
  | definition (value : Option Term) (hint : Hint)
  /-- A `theorem`. -/
  | proof (value : Option Term)
  /-- An `opaque` constant. -/
  | sealed (value : Option Term)
  | quotient
  | family (facts : Family)
  | constructor (facts : Constructor)
  | recursor (facts : Recursor)

structure Constant where
  name : Name
  parameters : List Name
  type : Term
  form : ConstantForm
  safety : Safety := .safe

instance : Keyed Constant Name := ⟨Constant.name⟩

def ConstantForm.value? : ConstantForm → Option Term
  | .definition value _ | .proof value | .sealed value => value
  | _ => none

/-- The hint of what may be unfolded. -/
def Constant.hint? (constant : Constant) : Option Hint :=
  match constant.form with
  | .definition _ hint => some hint
  | .proof _ => some .last
  | _ => none

/-- The terms a constant consists of, as far as they are read. -/
def Constant.terms (constant : Constant) : List Term :=
  constant.type :: match constant.form with
    | .recursor facts => facts.rules.map Rule.value
    | form => form.value?.toList

/-! ### The state -/

/-- What is wrong with a declaration, in the kinds of Lean's `Kernel.Exception`. -/
inductive Refusal where
  | unknownConstant (name : Name)
  | declaredAlready (name : Name)
  | valueType (given : Term)
  | noFunction (term : Term)
  | noType (term : Term)
  | letType (name : Name) (given expected : Term)
  | argumentType (application function argument : Term)
  | projection (term : Term)
  | noProposition (type : Term)
  | other (why : String)

/-- The terms it shows. -/
def Refusal.terms : Refusal → List Term
  | .valueType term | .noFunction term | .noType term | .projection term | .noProposition term => [term]
  | .letType _ given expected => [given, expected]
  | .argumentType application function argument => [application, function, argument]
  | .unknownConstant _ | .declaredAlready _ | .other _ => []

/-- Where the kernel stops short of a verdict. -/
inductive Limit where
  | depth
  | steps
  /-- Whoever asked wants no answer any more. -/
  | interrupted
  | other (why : String)

inductive Stop where
  | refused (why : Refusal)
  | gaveUp (why : Limit)

instance : ToString Refusal where
  toString
    | .unknownConstant name => s!"unknown constant {name}"
    | .declaredAlready name => s!"already declared {name}"
    | .valueType _ => "declaration type mismatch"
    | .noFunction _ => "function expected"
    | .noType _ => "type expected"
    | .letType .. => "let type mismatch"
    | .argumentType .. => "application type mismatch"
    | .projection _ => "invalid projection"
    | .noProposition _ => "theorem type is no proposition"
    | .other why => why

instance : ToString Limit where
  toString
    | .depth => "deep recursion"
    | .steps => "too many steps"
    | .interrupted => "interrupted"
    | .other why => why

/-- `untyped`: why the kernel cannot say its type, for a variable that it knows by its name alone. -/
structure Local where
  type : Term
  value : Option Term
  label : Label
  untyped : Option String := none

/-- What one declaration's check stands on. `eager`: numerals are computed though locals are about. `computes`: off
while a function on numerals is compared with its own definition. `declaredLevels`: none while they are not asked for. -/
structure Checker where
  safety : Safety := .safe
  locals : Array Local := #[]
  eager : Bool := false
  computes : Bool := true
  declaredLevels : Option (List Name) := none
  /-- The constants whose levels are given by parameters of the kernel's own making (`Level.filled`). -/
  renewed : Name → Bool := fun _ => false

/-- What a check remembers, forgotten whenever the constants grow, as it was found with fewer. -/
structure Findings where
  inferred : Map Term Term := {}
  checked : Map Term Term := {}
  heads : Map Term Term := {}
  normals : Map Term Term := {}
  /-- A constant's value, or a recursor's rule for a constructor, with the levels of a head: by the head and the name of the
  constant or constructor. -/
  leveled : Map (Term × Name) Term := {}
  samePairs : Set (Term × Term) := {}
  differentPairs : Set (Term × Term) := {}

/-- What a walk made of a part, known by its dress, at a depth. -/
structure Replacement where
  dress : UInt64
  depth : Nat
  made : Term

instance : Keyed Replacement (UInt64 × Nat) := ⟨fun { dress, depth, .. } => (dress, depth)⟩

/-- `made`: how many terms were ever made; a number is not given twice, though terms are forgotten. `held`: how many of
them stay, up to the last one a constant consists of. `unsettled`: the constants declared without a
verdict; what uses one gets none either. -/
structure State where
  terms : Table Term := {}
  made : UInt64 := 0
  held : UInt64 := 0
  /-- What the walk under way made of each part at each depth (Substitute.lean). -/
  replacements : Table Replacement := {}
  constants : Table Constant := {}
  /-- The constants found outside. -/
  found : Table Constant := {}
  /-- The values of those found outside that were unfolded. -/
  values : Map Name Term := {}
  /-- What the inductive declaration under way has added, so that a refusal can take it back. -/
  additions : Table Constant := {}
  unsettled : Set Name := {}
  hasQuotients : Bool := false
  checker : Checker := {}
  /-- The places of the locals the checker is inside at the moment, the inner ones first. -/
  scope : List Nat := []
  /-- How deep the checker has called itself. -/
  depth : Nat := 0
  findings : Findings := {}
  /-- The steps taken for the declaration under way. -/
  steps : Nat := 0
  /-- The constants unfolded so far, if `Outside.diagnoses`. -/
  unfoldings : Array Name := #[]

/-- Where a constant's compiled code is run to know its value. -/
structure Compiled where
  truth : Name → Except String Bool := fun _ => throw "compiled code is not run: Lean.reduceBool"
  number : Name → Except String Nat := fun _ => throw "compiled code is not run: Lean.reduceNat"

/-- How many steps a declaration may take where who asks sets no limit of their own. -/
def mostSteps := 50000000

/-- Who asks the kernel: where the constants are that were declared before, and how far a check may go. `deepest`: how
deep the checker may call itself. -/
structure Outside where
  constant? : Name → EStateM Stop State (Option Constant) := fun _ => pure none
  /-- The value of a constant that `constant?` gave without one. -/
  value? : Name → EStateM Stop State (Option Term) := fun _ => pure none
  compiled : Compiled := {}
  deepest : Nat := 40000
  mostSteps : Option Nat := some Kernel.mostSteps
  /-- Whether the answer is wanted no more, asked now and then. -/
  isInterrupted : Unit → Bool := fun _ => false
  /-- Whether the constants unfolded are to be told. -/
  diagnoses : Bool := false

abbrev KernelM := ReaderT Outside (EStateM Stop State)

def refuseFor (why : Refusal) : KernelM α := throw (.refused why)
def refuse (why : String) : KernelM α := refuseFor (.other why)
def giveUp (why : Limit) : KernelM α := throw (.gaveUp why)

/-! ### Terms made -/

/-- To be inlined where the kind of the form is known: then the form is made only where there is no such term. -/
@[inline] def makeInline (form : Form Term) : KernelM Term := modifyGet fun state =>
  let slot := state.terms.slotWhere form.code fun term => form.isSameAs term.form
  match state.terms.recordAt? slot with
  | some term =>
    if form.isDressedAs term.form then (term, state) else
    ({ term with form, dress := state.made }, { state with made := state.made + 1 })
  | none =>
    let term := form.numbered state.made
    (term, { state with terms := state.terms.addAt slot term, made := state.made + 1 })

def make (form : Form Term) : KernelM Term := makeInline form
def apply (function argument : Term) : KernelM Term := makeInline (.apply function argument)

def hold (term : Term) : KernelM Unit := modify fun state => { state with held := max state.held (term.number + 1) }

/-- Holds every term made so far, and gives their count. -/
def holdTerms : KernelM UInt64 := modifyGet fun state => (state.made, { state with held := state.made })

/-- A function of its own, not to be inlined: a test that reads `held` from the state would keep the whole state, and the
table be copied. -/
@[noinline] def termsUpTo (held : UInt64) (terms : Table Term) : Table Term := terms.withdrawn (·.number ≥ held)

/-- Forgets the terms made after the last one held. -/
def forgetTerms : KernelM Unit := modify fun state => { state with terms := termsUpTo state.held state.terms }

/-- The constant without levels. -/
def plain (name : Name) : KernelM Term := make (.constant name [])
def natural (value : Nat) : KernelM Term := make (.natural value)
/-- The function applied to the items, or to those from `start` up to `stop`. -/
def applied (function : Term) (items : Array Term) (start := 0) (stop := items.size) : KernelM Term :=
  items.foldlM apply function start stop

/-! ### Constants found and added -/

def constant? (name : Name) : KernelM (Option Constant) := do
  let { constants, found, .. } ← get
  if let some known := constants.find? name <|> found.find? name then return known
  let some known ← (← read).constant? name | return none
  modify fun state => { state with found := state.found.add known }
  known.terms.forM hold
  return known

/-- The value of a constant that may be unfolded. -/
def valueOf (constant : Constant) : KernelM Term := do
  if let some value := constant.form.value? <|> (← get).values.value? constant.name then return value
  let some value ← (← read).value? constant.name | refuse s!"the value of {constant.name} is not known"
  modify fun state => { state with values := state.values.add (constant.name, value) }
  hold value
  return value

/-- The constant, if there is one; no verdict where it was declared without one. -/
def known? (name : Name) : KernelM (Option Constant) := do
  let known ← constant? name
  if known.isNone && (← get).unsettled.contains name then giveUp (.other s!"uses {name}, which has no verdict")
  return known

def constantNamed (name : Name) : KernelM Constant := do
  let some found ← known? name | refuseFor (.unknownConstant name)
  return found

def familyNamed? (name : Name) : KernelM (Option Family) := do
  return match (← constantNamed name).form with
    | .family facts => some facts
    | _ => none

def constructorNamed? (name : Name) : KernelM (Option Constructor) := do
  return match (← constantNamed name).form with
    | .constructor facts => some facts
    | _ => none

/-- Whether it is a type of one constructor and no indices that doesn't contain itself. -/
def Family.isPlainStructure (family : Family) : Bool :=
  family.constructors.length == 1 && family.indices == 0 && !family.recursive

/-- The only constructor of a plain structure of this name. -/
def structureConstructor? (name : Name) : KernelM (Option (Name × Constructor)) := do
  let some family ← familyNamed? name | return none
  unless family.isPlainStructure do return none
  let [constructor] := family.constructors | return none
  return (← constructorNamed? constructor).map (constructor, ·)

def addConstant (constant : Constant) : KernelM Unit := do
  modify fun state => { state with constants := state.constants.add constant }
  constant.terms.forM hold

/-- Takes back the constants added last, as long as they are of these names. -/
def withdrawConstants (names : Name → Bool) : KernelM Unit := modify fun state =>
  { state with constants := state.constants.withdrawn (names ·.name) }

def refuseTwice (name : Name) : KernelM Unit := do
  if (← constant? name).isSome then refuseFor (.declaredAlready name)

/-! ### The checker -/

def modifyChecker (change : Checker → Checker) : KernelM Unit := modify fun state =>
  { state with checker := change state.checker }

/-- For who checks one declaration after the other: each may take as many steps as the first. -/
def startSteps : KernelM Unit := modify ({ · with steps := 0 })

def forgetFindings : KernelM Unit := modify ({ · with findings := {} })

/-- A question asked of a checker that remembers nothing, as Lean's kernel asks all it has to know of an inductive type: what is known
saves steps, and these are counted. -/
def afresh (ask : KernelM α) : KernelM α := do
  forgetFindings
  ask

/-- A checker that remembers nothing, for a declaration of this safety. -/
def newChecker (safety : Safety := .safe) : KernelM Unit := do
  modify ({ · with checker := { safety }, scope := [], depth := 0 })
  forgetFindings

/-- The constants whose parameters are of the kernel's own making from here on. -/
def renew (renewed : Name → Bool) : KernelM Unit := modifyChecker ({ · with renewed })

def addLocal (added : Local) : KernelM Term := do
  modifyChecker fun checker => { checker with locals := checker.locals.push added }
  -- counted in the new state: read from the old one, that would be kept, and its locals copied to grow
  let place := (← get).checker.locals.size - 1
  modify fun state => { state with scope := place :: state.scope }
  make (.free place)

/-- Opens locals that a later refusal is not about. -/
def aside (act : KernelM α) : KernelM α := do
  let { scope, .. } ← get
  let made ← act
  modify ({ · with scope })
  return made

def newLocal (type : Term) (label : Label := {}) (value : Option Term := none) : KernelM Term :=
  addLocal { type, value, label }

def newUntyped (name : Name) (why : String) : KernelM Term := do
  addLocal { type := ← make (.sort .zero), value := none, label := name, untyped := some why }

def localOf (term : Term) : KernelM Local := do
  if let .free place := term.form then
    if let some found := (← get).checker.locals[place]? then return found
  refuse "a local expected"

end Kernel
