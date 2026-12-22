import Kernel.Terms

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

inductive ConstantForm where
  /-- An `axiom`. -/
  | assumption
  | definition (value : Term) (hint : Hint)
  /-- A `theorem`. -/
  | proof (value : Term)
  /-- An `opaque` constant. -/
  | sealed (value : Term)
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
  | .definition value _ | .proof value | .sealed value => some value
  | _ => none

/-- The value and hint of what may be unfolded. -/
def Constant.unfoldable? (constant : Constant) : Option (Term × Hint) :=
  match constant.form with
  | .definition value hint => some (value, hint)
  | .proof value => some (value, .last)
  | _ => none

/-- The terms a constant consists of. -/
def Constant.terms (constant : Constant) : List Term :=
  constant.type :: match constant.form with
    | .recursor facts => facts.rules.map Rule.value
    | form => form.value?.toList

/-! ### The state -/

/-- Why there is no more to say of a declaration: `gaveUp` is no verdict, the kernel stopped short of one. -/
inductive Stop where
  | refused (why : String)
  | gaveUp (why : String)

structure Local where
  type : Term
  value : Option Term
  name : Name

/-- What one declaration's check stands on. `eager`: numerals are computed though locals are about. `computes`: off
while a function on numerals is compared with its own definition. `declaredLevels`: none while they are not asked for. -/
structure Checker where
  safety : Safety := .safe
  locals : Array Local := #[]
  depth : Nat := 0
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
  unfolded : Map Term Term := {}
  samePairs : Set (Term × Term) := {}
  differentPairs : Set (Term × Term) := {}
  steps : Nat := 0

/-- `made`: how many terms were ever made; a number is not given twice, though terms are forgotten. `held`: how many of
them stay, up to the last one a constant consists of. `unsettled`: the constants declared without a
verdict; what uses one gets none either. -/
structure State where
  terms : Table Term := {}
  made : Nat := 0
  held : Nat := 0
  /-- What the walk under way made of each part at each depth (Substitute.lean). -/
  replacements : Map (Term × Nat) Term := {}
  constants : Table Constant := {}
  /-- What the inductive declaration under way has added, so that a refusal can take it back. -/
  additions : Table Constant := {}
  unsettled : Set Name := {}
  hasQuotients : Bool := false
  checker : Checker := {}
  findings : Findings := {}

abbrev KernelM := EStateM Stop State

def refuse (why : String) : KernelM α := throw (.refused why)
def giveUp (why : String) : KernelM α := throw (.gaveUp why)

/-! ### Terms made -/

def make (form : Form Term) : KernelM Term := modifyGet fun state =>
  match state.terms.find? form with
  | some term => (term, state)
  | none =>
    let term := form.numbered state.made
    (term, { state with terms := state.terms.add term, made := state.made + 1 })

def hold (term : Term) : KernelM Unit := modify fun state => { state with held := Nat.max state.held (term.number + 1) }

/-! These two are not inlined: what is read of the state is read by them alone, as code that reads a field late keeps the
whole state till then, and a table that is still held elsewhere is copied when it grows. -/

/-- Holds every term made so far, and gives their count. -/
@[noinline] def holdTerms : KernelM Nat := modifyGet fun state => (state.made, { state with held := state.made })
@[noinline] def termsUpTo (held : Nat) (terms : Table Term) : Table Term := terms.withdrawn (·.number ≥ held)

/-- Forgets the terms made after the last one held. -/
def forgetTerms : KernelM Unit := modify fun state => { state with terms := termsUpTo state.held state.terms }

/-- The constant without levels. -/
def plain (name : Name) : KernelM Term := make (.constant name [])
def natural (value : Nat) : KernelM Term := make (.natural value)
def apply (function argument : Term) : KernelM Term := make (.apply function argument)
/-- The function applied to the items, or to those from `start` up to `stop`. -/
def applied (function : Term) (items : Array Term) (start := 0) (stop := items.size) : KernelM Term :=
  items.foldlM apply function start stop

/-! ### Constants found and added -/

/-- The constant, if there is one; no verdict where it was declared without one. -/
def known? (name : Name) : KernelM (Option Constant) := do
  let state ← get
  let found := state.constants.find? name
  if found.isNone && state.unsettled.contains name then giveUp s!"uses {name}, which has no verdict"
  return found

def constantNamed (name : Name) : KernelM Constant := do
  let some found ← known? name | refuse s!"unknown constant {name}"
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
  if (← get).constants.contains name then refuse s!"already declared {name}"

/-! ### The checker -/

def modifyChecker (change : Checker → Checker) : KernelM Unit := modify fun state =>
  { state with checker := change state.checker }

def forgetFindings : KernelM Unit := modify ({ · with findings := {} })

/-- A checker that remembers nothing, for a declaration of this safety. -/
def newChecker (safety : Safety := .safe) : KernelM Unit := do
  modifyChecker fun _ => { safety }
  forgetFindings

/-- The constants whose parameters are of the kernel's own making from here on. -/
def renew (renewed : Name → Bool) : KernelM Unit := modifyChecker ({ · with renewed })

def newLocal (type : Term) (name : Name := .anonymous) (value : Option Term := none) : KernelM Term := do
  let place := (← get).checker.locals.size
  modifyChecker fun checker => { checker with locals := checker.locals.push { type, value, name } }
  make (.free place)

def localOf (term : Term) : KernelM Local := do
  if let .free place := term.form then
    if let some found := (← get).checker.locals[place]? then return found
  refuse "a local expected"

end Kernel
