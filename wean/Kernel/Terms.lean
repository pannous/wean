import wean.Kernel.Levels
import Lean.Data.KVMap

/-!
Terms, each distinct one once and numbered (State.lean `make`), so two are the same exactly when their numbers are, and
every cache is keyed by a number (notes/plan.md "Designed in from the first day").
-/

namespace Kernel
open Lean (Name)

/-- How a function's argument is given; `opaquely`: how a `have` gives its value. -/
inductive Manner where
  | explicit | implicit | strictImplicit | byInstance | opaquely
  deriving BEq, Inhabited

/-- A binder's name and manner, for showing and for the elaborator only and no part of the term, so all are equal. -/
structure Label where
  name : Name := .anonymous
  manner : Manner := .explicit

instance : Coe Name Label := ⟨({ name := · })⟩
def implicitly (name : Name) : Label := { name, manner := .implicit }
instance : BEq Label := ⟨fun _ _ => true⟩
instance : Hashable Label := ⟨fun _ => 0⟩

/-- What metadata says around a term, for the elaborator only and no part of the term, so all are equal. -/
structure Mark where
  said : Lean.KVMap := {}
instance : BEq Mark := ⟨fun _ _ => true⟩
instance : Hashable Mark := ⟨fun _ => 0⟩

inductive Binder where
  | lambda | pi
  deriving BEq, Hashable

/-- One step of a term, over the terms it holds. -/
inductive Form (τ : Type) where
  /-- The count of binders between it and its own. -/
  | bound (index : Nat)
  /-- A binder the kernel is inside, by its place among the checker's locals. -/
  | free (place : Nat)
  | sort (level : Level)
  | constant (name : Name) (levels : List Level)
  | natural (value : Nat)
  | text (value : String)
  | apply (function argument : τ)
  | binder (kind : Binder) (label : Label) (domain body : τ)
  | letIn (label : Label) (type value body : τ)
  /-- The field is counted from 0. -/
  | projection (family : Name) (field : Nat) (value : τ)
  /-- The term that metadata stands around. -/
  | marked (mark : Mark) (term : τ)

/-- `loose`: how many binders around it its loose variables reach. Terms that differ in their labels and marks have the same number,
each its own `dress`. `size`: how many parts it has, a shared one as often as it stands there, counted up to `mostCounted`. -/
structure Term where
  number : UInt64
  dress : UInt64
  size : UInt32
  loose : Nat
  holdsFree : Bool
  holdsParameter : Bool
  form : Form Term

instance : Inhabited Term := ⟨{ number := 0, dress := 0, size := 1, loose := 0, holdsFree := false, holdsParameter := false, form := .sort .zero }⟩
instance : BEq Term := ⟨fun left right => left.number == right.number⟩
instance : Hashable Term := ⟨Term.number⟩
instance : Keyed Term (Form Term) := ⟨Term.form⟩

def mostCounted : UInt32 := 1000
/-- Whether it holds no term. -/
@[inline] def Term.isLeaf (term : Term) : Bool := term.size == 1

namespace Form

/-- Asked for every term that is made: the parts are the same exactly when their numbers are. -/
@[inline] def isSameAs (form other : Form Term) : Bool :=
  match form, other with
  | apply one two, apply one' two' => one == one' && two == two'
  | bound index, bound index' => index == index'
  | constant name levels, constant name' levels' => name == name' && levels == levels'
  | binder kind _ one two, binder kind' _ one' two' => one == one' && two == two' && kind == kind'
  | free place, free place' => place == place'
  | projection family field value, projection family' field' value' => value == value' && field == field' && family == family'
  | sort level, sort level' => level == level'
  | letIn _ one two three, letIn _ one' two' three' => one == one' && two == two' && three == three'
  | natural value, natural value' => value == value'
  | text value, text value' => value == value'
  | marked _ term, marked _ term' => term == term'
  | _, _ => false

/-- Forms of different kinds may have the same: what tells most of them apart are the numbers. These are mixed, as a sum of
multiples would give forms whose numbers differ in step (f 1, g 2, h 3) slots in a row (Table.lean `firstSlot`). -/
@[inline] def code (form : Form Term) : UInt64 :=
  match form with
  | apply function argument => mixHash (hash function) (hash argument)
  | bound index => mixHash 1 (hash index)
  | constant name levels => mixHash (hash levels) (hash name)
  | binder _ _ domain body => mixHash (hash body) (hash domain)
  | free place => mixHash 2 (hash place)
  | projection _ field value => mixHash (hash value) (hash field)
  | sort level => hash level
  | letIn _ type value body => mixHash (hash body ^^^ hash type) (hash value)
  | natural value => mixHash 3 (hash value)
  | text value => hash value
  | marked _ term => mixHash 4 (hash term)

instance : BEq (Form Term) := ⟨isSameAs⟩
instance : Hashable (Form Term) := ⟨code⟩

/-- Every term held, in order, each with the count of binders the form puts above it. -/
@[inline] def fold (form : Form τ) (start : σ) (step : σ → τ → Nat → σ) : σ :=
  match form with
  | apply function argument => step (step start function 0) argument 0
  | binder _ _ domain body => step (step start domain 0) body 1
  | letIn _ type value body => step (step (step start type 0) value 0) body 1
  | projection _ _ value => step start value 0
  | marked _ term => step start term 0
  | bound _ | free _ | sort _ | constant .. | natural _ | text _ => start

/-- The form with every term held changed. -/
@[inline] def changed [Monad m] (form : Form τ) (change : τ → Nat → m τ) : m (Form τ) :=
  match form with
  | apply function argument => return apply (← change function 0) (← change argument 0)
  | binder kind label domain body => return binder kind label (← change domain 0) (← change body 1)
  | letIn label type value body => return letIn label (← change type 0) (← change value 0) (← change body 1)
  | projection family field value => return projection family field (← change value 0)
  | marked mark term => return marked mark (← change term 0)
  | bound _ | free _ | sort _ | constant .. | natural _ | text _ => return form

/-- Whether two equal forms have the same labels and marks too, down to their leaves. -/
@[inline] def isDressedAs (form other : Form Term) : Bool :=
  let same (one other : Term) := one.dress == other.dress
  let named (one other : Label) := one.name == other.name && one.manner == other.manner
  match form, other with
  | apply one two, apply one' two' => same one one' && same two two'
  | binder _ label one two, binder _ label' one' two' => named label label' && same one one' && same two two'
  | letIn label one two three, letIn label' one' two' three' =>
    named label label' && same one one' && same two two' && same three three'
  | projection _ _ one, projection _ _ one' => same one one'
  | marked mark one, marked mark' one' => mark.said == mark'.said && same one one'
  | _, _ => true

/-- The term of this form and number, the first of them. -/
@[inline] def numbered (form : Form Term) (number : UInt64) : Term where
  number
  dress := number
  size := form.fold 1 fun size part _ => min mostCounted (size + part.size)
  loose := match form with
    | bound index => index + 1
    | _ => form.fold 0 fun reach part under => Nat.max reach (part.loose - under)
  holdsFree := form matches free _ || form.fold false fun found part _ => found || part.holdsFree
  holdsParameter := match form with
    | sort level => level.isOpen
    | constant _ levels => levels.any (·.isOpen)
    | _ => form.fold false fun found part _ => found || part.holdsParameter
  form

end Form

namespace Term

/-- The other one if both are the same term: what is remembered of a term is so of all that differ from it in their labels
alone, but one that is its own result keeps its own. -/
@[inline] def inDressOf (term other : Term) : Term := if term == other then other else term

/-! ### Applications -/

partial def head (term : Term) : Term :=
  match term.form with
  | .apply function _ => function.head
  | _ => term

partial def argumentCount (term : Term) : Nat :=
  match term.form with
  | .apply function _ => function.argumentCount + 1
  | _ => 0

partial def arguments (term : Term) : Array Term :=
  let rec collect (term : Term) (found : Array Term) :=
    match term.form with
    | .apply function argument => collect function (found.push argument)
    | _ => found
  (collect term (.emptyWithCapacity term.argumentCount)).reverse

def isApply (term : Term) : Bool := term.form matches .apply ..
def isLambda (term : Term) : Bool := term.form matches .binder .lambda ..

def isConstant (term : Term) : Bool := term.form matches .constant ..
def isConstantNamed (term : Term) (name : Name) : Bool :=
  match term.form with
  | .constant other _ => other == name
  | _ => false

/-- Whether the term is this constant without levels. -/
def isPlain (term : Term) (name : Name) : Bool :=
  match term.form with
  | .constant other [] => other == name
  | _ => false

/-- The domains of a function type as far as it is written, each still under the binders before it. -/
partial def writtenDomains (type : Term) : List Term :=
  match type.form with
  | .binder .pi _ domain body => domain :: body.writtenDomains
  | _ => []

/-- Whether the variable bound `index` binders further out occurs. -/
partial def mentions (term : Term) (index : Nat) : Bool :=
  (search term index).run' {}
where
  search (term : Term) (index : Nat) : StateM (Set (Term × Nat)) Bool := do
    if term.loose ≤ index then return false
    if let .bound other := term.form then return other == index
    if (← get).contains (term, index) then return false
    modify (·.including (term, index))
    term.form.fold (pure false) fun found part under => found <||> search part (index + under)

/-- Whether the type of a later argument that is given explicitly tells the one bound `index` binders further out. -/
partial def tells (body : Term) (index : Nat) : Bool :=
  match body.form with
  | .binder .pi label domain rest =>
    (label.manner == .explicit && domain.mentions index) || rest.tells (index + 1)
  | _ => false

/-- Whether a part of the term meets the condition. -/
partial def holds (term : Term) (meets : Term → Bool) : Bool :=
  (search term).run' {}
where
  search (term : Term) : StateM (Set Term) Bool := do
    if meets term then return true
    if term.isLeaf || (← get).contains term then return false
    modify (·.including term)
    term.form.fold (pure false) fun found part _ => found <||> search part

end Term

end Kernel
