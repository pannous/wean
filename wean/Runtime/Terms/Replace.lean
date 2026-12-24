import wean.Runtime.Terms.Data
import Lean.Util.FindExpr

/-!
Terms with some of their parts replaced, and parts looked for (`kernel/replace_fn.cpp`, `for_each_fn.cpp`,
`instantiate.cpp`, `abstract.cpp`).
-/

namespace Runtime.Terms
open Lean

/-! ## Replacing -/

/-- The term with each part for which `change` gives another replaced by that. `change` learns how many binders the
part lies below, counted by `step`; it is asked once for a shared part at each depth. A part that `stays` for certain
is neither walked through nor remembered. -/
@[specialize] partial def replaceFrom (step : UInt32) (stays : Expr → UInt32 → Bool)
    (change : Expr → UInt32 → BaseIO (Option Expr)) (seen : @& Seen Expr) (term : @& Expr) (depth : UInt32) :
    BaseIO Expr := do
  if stays term depth then return term
  seen.once (isShared term) (keyOf term depth) do
    if let some made ← change term depth then return made
    match term with
    | .mdata _ body => return term.updateMData! (← replaceFrom step stays change seen body depth)
    | .proj _ _ body => return term.updateProj! (← replaceFrom step stays change seen body depth)
    | .app function argument =>
      let function ← replaceFrom step stays change seen function depth
      let argument ← replaceFrom step stays change seen argument depth
      return term.updateApp! function argument
    | .lam _ type body _ =>
      let type ← replaceFrom step stays change seen type depth
      let body ← replaceFrom step stays change seen body (depth + step)
      return term.updateLambdaE! type body
    | .forallE _ type body _ =>
      let type ← replaceFrom step stays change seen type depth
      let body ← replaceFrom step stays change seen body (depth + step)
      return term.updateForallE! type body
    | .letE _ type value body _ =>
      let type ← replaceFrom step stays change seen type depth
      let value ← replaceFrom step stays change seen value depth
      let body ← replaceFrom step stays change seen body (depth + step)
      return term.updateLetE! type value body
    | _ => return term

@[inline] def replaceBelow (term : @& Expr) (stays : Expr → UInt32 → Bool)
    (change : Expr → UInt32 → BaseIO (Option Expr)) : BaseIO Expr := do
  replaceFrom 1 stays change (← Seen.new Expr) term 0

@[export lean_replace_expr]
def replaceByFunction (change term : Address) : BaseIO Expr := do
  let change ← lent (α := Expr → Option Expr) change
  let term ← lent (α := Expr) term
  replaceFrom 0 (fun _ _ => false) (fun part _ => pure (change part)) (← Seen.new Expr) term 0

/-! ## Bound variables -/

/-- Changes the variables that are free in a term from `first` on: `change` gets the variable's number from there. -/
@[inline] def mapVariables (term : @& Expr) (first : Nat) (change : Nat → UInt32 → BaseIO Expr) :
    BaseIO Expr := do
  if first ≥ term.looseBVarRange then return term
  replaceBelow term (fun part depth => first + depth.toNat ≥ part.looseBVarRange) fun part depth => do
    let .bvar index := part | return none
    return some (← change (index - (first + depth.toNat)) depth)

def liftFrom (term : @& Expr) (first amount : Nat) : BaseIO Expr := do
  if amount == 0 then return term
  mapVariables term first fun index depth => return .bvar (index + first + depth.toNat + amount)

def lowerFrom (term : @& Expr) (first amount : Nat) : BaseIO Expr := do
  if amount == 0 || first < amount then return term
  mapVariables term first fun index depth => return .bvar (index + first + depth.toNat - amount)

/-- Puts `count` values in the place of the outermost variables. -/
@[inline] def putIn (term : @& Expr) (count : Nat) (value : Nat → Expr) : BaseIO Expr := do
  if count == 0 then return term
  mapVariables term 0 fun index depth =>
    if index < count then liftFrom (value index) 0 depth.toNat else return .bvar (index + depth.toNat - count)

@[export lean_expr_lift_loose_bvars]
def liftVariables (term first amount : Address) : BaseIO Expr := do
  liftFrom (← lent term) (← lent first) (← lent amount)

@[export lean_expr_lower_loose_bvars]
def lowerVariables (term first amount : Address) : BaseIO Expr := do
  lowerFrom (← lent term) (← lent first) (← lent amount)

@[export lean_expr_instantiate1]
def putOne (term value : Address) : BaseIO Expr := do
  let value : Expr ← lent value
  putIn (← lent term) 1 fun _ => value

/-- The values of an array from `first` up to `stop`, in their order or from the last on. -/
def putRange (name : String) (reversed : Bool) (term first stop values : Address) : BaseIO Expr := do
  let first : Nat ← lent first
  let stop : Nat ← lent stop
  let values : Array Expr ← lent values
  if first > stop || stop > values.size then panicWith s!"invalid range for {name}"
  putIn (← lent term) (stop - first) fun index =>
    values[if reversed then stop - 1 - index else first + index]!

@[export lean_expr_instantiate_range]
def putInOrder := putRange "Expr.instantiateRange" false

@[export lean_expr_instantiate_rev_range]
def putReversed := putRange "Expr.instantiateRevRange" true

@[export lean_expr_instantiate]
def putAll (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  putIn (← lent term) values.size fun index => values[index]!

@[export lean_expr_instantiate_rev]
def putAllReversed (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  putIn (← lent term) values.size fun index => values[values.size - 1 - index]!

/-! ## Abstraction -/

/-- The place of the last of the first `count` values that is the same free variable or metavariable, or
their number if there is none. -/
def placeIn (values : @& Array Expr) (part : @& Expr) (all : Nat) : Nat → Nat
  | 0 => all
  | count + 1 =>
    let same := match part, values[count]! with
      | .fvar a, .fvar b => a == b
      | .mvar a, .mvar b => a == b
      | _, _ => false
    if same then count else placeIn values part all count

def abstractFirst (term : @& Expr) (count : Nat) (values : Array Expr) : BaseIO Expr := do
  replaceBelow term (fun part _ => !part.hasFVar && !part.hasMVar) fun part depth => do
    if !(part.isFVar || part.isMVar) then return none
    let place := placeIn values part count count
    if place == count then return none
    return some (.bvar (depth.toNat + count - place - 1))

@[export lean_expr_abstract_range]
def abstractRange (term count values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  abstractFirst (← lent term) (min (← lent count) values.size) values

@[export lean_expr_abstract]
def abstractAll (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  abstractFirst (← lent term) values.size values

/-! ## Looking for a part -/

@[inline] def orThen {α : Type} (first second : BaseIO (Option α)) : BaseIO (Option α) := do
  if let some found ← first then return found else second

/-- Whether a term has terms as its parts. -/
@[inline] def hasParts : (term : @& Expr) → Bool
  | .bvar _ | .fvar _ | .mvar _ | .sort _ | .const .. | .lit _ => false
  | _ => true

/-- The first part that `test` finds, from the outside in and from left to right. The functions of an application with
several arguments are parts of their own only if `partials` says so; `head` marks one that is not. A part without parts
is tested again where it is met again: that takes less than to remember it. -/
@[specialize] partial def findFrom (partials : Bool) (step : UInt32) (test : Expr → UInt32 → Expr.FindStep)
    (seen : @& Seen Unit) (term : @& Expr) (depth : UInt32) (head : Bool := false) : BaseIO (Option Expr) := do
  if let (true, .app function argument) := (head, term) then
    orThen (findFrom partials step test seen function depth true) (findFrom partials step test seen argument depth)
  else
  if isShared term && hasParts term then
    if ← seen.wasHere (keyOf term depth) then return none
  match test term depth with
  | .found => return some term
  | .done => return none
  | .visit =>
    match term with
    | .mdata _ body | .proj _ _ body => findFrom partials step test seen body depth
    | .app function argument =>
      orThen (findFrom partials step test seen function depth !partials) (findFrom partials step test seen argument depth)
    | .lam _ type body _ | .forallE _ type body _ =>
      orThen (findFrom partials step test seen type depth) (findFrom partials step test seen body (depth + step))
    | .letE _ type value body _ =>
      orThen (findFrom partials step test seen type depth) <|
        orThen (findFrom partials step test seen value depth) (findFrom partials step test seen body (depth + step))
    | _ => return none

@[export lean_find_expr]
def find (test term : Address) : BaseIO (Option Expr) := do
  let test ← lent (α := Expr → Bool) test
  let term ← lent (α := Expr) term
  findFrom true 0 (fun part _ => if test part then .found else .visit) (← Seen.new Unit) term 0

instance : Nonempty Expr.FindStep := ⟨.done⟩

@[export lean_find_ext_expr]
def findStepwise (test term : Address) : BaseIO (Option Expr) := do
  let test ← lent (α := Expr → Expr.FindStep) test
  let term ← lent (α := Expr) term
  findFrom false 0 (fun part _ => test part) (← Seen.new Unit) term 0

def hasVariable (term : @& Expr) (index : Nat) : BaseIO Bool := do
  if index ≥ term.looseBVarRange then return false
  let found ← findFrom true 1 (seen := ← Seen.new Unit) (term := term) (depth := 0) fun part depth =>
    let wanted := index + depth.toNat
    if wanted ≥ part.looseBVarRange then .done else
    match part with
    | .bvar index => if index == wanted then .found else .done
    | _ => .visit
  return found.isSome

@[export lean_expr_has_loose_bvar]
def hasLooseVariable (term index : Address) : BaseIO Bool := do
  hasVariable (← lent term) (← lent index)

end Runtime.Terms
