import Kernel.Levels

/-!
Terms, each distinct one once and numbered (State.lean `make`), so two are the same exactly when their numbers are, and
every cache is keyed by a number (notes/plan.md "Designed in from the first day").
-/

namespace Kernel
open Lean (Name)

/-- A binder's name, for showing only and no part of the term, so all are equal: of two terms alike but for it, the
first one's stays. -/
structure Label where
  name : Name := .anonymous

instance : BEq Label := ⟨fun _ _ => true⟩
instance : Hashable Label := ⟨fun _ => 0⟩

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
  /-- The term that metadata stands around: what it says is left out, as Lean's reader of export files does. -/
  | marked (term : τ)
  deriving BEq, Hashable

/-- `loose`: how many binders around it its loose variables reach. -/
structure Term where
  number : Nat
  loose : Nat
  holdsFree : Bool
  holdsParameter : Bool
  form : Form Term

instance : Inhabited Term := ⟨{ number := 0, loose := 0, holdsFree := false, holdsParameter := false, form := .sort .zero }⟩
instance : BEq Term := ⟨fun left right => left.number == right.number⟩
instance : Hashable Term := ⟨fun term => hash term.number⟩
instance : Keyed Term (Form Term) := ⟨Term.form⟩

namespace Form

/-- Every term held, in order, each with the count of binders the form puts above it. -/
@[inline] def fold (form : Form τ) (start : σ) (step : σ → τ → Nat → σ) : σ :=
  match form with
  | apply function argument => step (step start function 0) argument 0
  | binder _ _ domain body => step (step start domain 0) body 1
  | letIn _ type value body => step (step (step start type 0) value 0) body 1
  | projection _ _ value => step start value 0
  | marked term => step start term 0
  | bound _ | free _ | sort _ | constant .. | natural _ | text _ => start

/-- The form with every term held changed. -/
@[inline] def changed [Monad m] (form : Form τ) (change : τ → Nat → m τ) : m (Form τ) :=
  match form with
  | apply function argument => return apply (← change function 0) (← change argument 0)
  | binder kind label domain body => return binder kind label (← change domain 0) (← change body 1)
  | letIn label type value body => return letIn label (← change type 0) (← change value 0) (← change body 1)
  | projection family field value => return projection family field (← change value 0)
  | marked term => return marked (← change term 0)
  | bound _ | free _ | sort _ | constant .. | natural _ | text _ => return form

def isLeaf (form : Form τ) : Bool := form.fold true fun _ _ _ => false

/-- The term of this form and number. -/
def numbered (form : Form Term) (number : Nat) : Term where
  number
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

/-- Whether a part of the term meets the condition. -/
partial def holds (term : Term) (meets : Term → Bool) : Bool :=
  (search term).run' {}
where
  search (term : Term) : StateM (Set Term) Bool := do
    if meets term then return true
    if term.form.isLeaf || (← get).contains term then return false
    modify (·.including term)
    term.form.fold (pure false) fun found part _ => found <||> search part

end Term

end Kernel
