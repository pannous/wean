import Runtime.Terms.Data
import Lean.Util.FindExpr

/-!
Terms with some of their parts replaced, and parts looked for (`kernel/replace_fn.cpp`, `for_each_fn.cpp`,
`instantiate.cpp`, `abstract.cpp`).
-/

namespace Runtime.Terms
open Lean

/-! ## Replacing -/

/-- The term with each part for which `change` gives another replaced by that. `change` learns how many binders the
part lies below, counted by `step`; it is asked once for a shared part at each depth. -/
@[specialize change] partial def replaceFrom (step : UInt32) (change : Expr → UInt32 → Option Expr) (term : @& Expr)
    (depth : UInt32) : StateM (Table Expr) Expr :=
  once (isShared term) (keyOf term depth) do
    if let some made := change term depth then return made
    match term with
    | .mdata _ body => return term.updateMData! (← replaceFrom step change body depth)
    | .proj _ _ body => return term.updateProj! (← replaceFrom step change body depth)
    | .app function argument =>
      let function ← replaceFrom step change function depth
      let argument ← replaceFrom step change argument depth
      return term.updateApp! function argument
    | .lam _ type body _ =>
      let type ← replaceFrom step change type depth
      let body ← replaceFrom step change body (depth + step)
      return term.updateLambdaE! type body
    | .forallE _ type body _ =>
      let type ← replaceFrom step change type depth
      let body ← replaceFrom step change body (depth + step)
      return term.updateForallE! type body
    | .letE _ type value body _ =>
      let type ← replaceFrom step change type depth
      let value ← replaceFrom step change value depth
      let body ← replaceFrom step change body (depth + step)
      return term.updateLetE! type value body
    | _ => return term

@[inline] def replaceBelow (term : @& Expr) (change : Expr → UInt32 → Option Expr) : Expr :=
  replaceFrom 1 change term 0 |>.run' {} |>.run

@[export lean_replace_expr]
def replaceByFunction (change term : Address) : BaseIO Expr := do
  let change ← lent (α := Expr → Option Expr) change
  let term ← lent (α := Expr) term
  return replaceFrom 0 (fun part _ => change part) term 0 |>.run' {} |>.run

/-! ## Bound variables -/

/-- Changes the variables that are free in a term from `first` on: `change` gets the variable's number from there. -/
@[inline] def mapVariables (term : @& Expr) (first : Nat) (change : Nat → UInt32 → Expr) : Expr :=
  if first ≥ term.looseBVarRange then term else
  replaceBelow term fun part depth =>
    let from' := first + depth.toNat
    if from' ≥ part.looseBVarRange then some part else
    match part with
    | .bvar index => if index ≥ from' then some (change (index - from') depth) else none
    | _ => none

def liftFrom (term : @& Expr) (first amount : Nat) : Expr :=
  if amount == 0 then term else
  mapVariables term first fun index depth => .bvar (index + first + depth.toNat + amount)

def lowerFrom (term : @& Expr) (first amount : Nat) : Expr :=
  if amount == 0 || first < amount then term else
  mapVariables term first fun index depth => .bvar (index + first + depth.toNat - amount)

/-- Puts `count` values in the place of the outermost variables. -/
@[inline] def putIn (term : @& Expr) (count : Nat) (value : Nat → Expr) : Expr :=
  if count == 0 then term else
  mapVariables term 0 fun index depth =>
    if index < count then liftFrom (value index) 0 depth.toNat else .bvar (index + depth.toNat - count)

@[export lean_expr_lift_loose_bvars]
def liftVariables (term first amount : Address) : BaseIO Expr := do
  return liftFrom (← lent term) (← lent first) (← lent amount)

@[export lean_expr_lower_loose_bvars]
def lowerVariables (term first amount : Address) : BaseIO Expr := do
  return lowerFrom (← lent term) (← lent first) (← lent amount)

@[export lean_expr_instantiate1]
def putOne (term value : Address) : BaseIO Expr := do
  let value : Expr ← lent value
  return putIn (← lent term) 1 fun _ => value

/-- The values of an array from `first` up to `stop`, in their order or from the last on. -/
def putRange (name : String) (reversed : Bool) (term first stop values : Address) : BaseIO Expr := do
  let first : Nat ← lent first
  let stop : Nat ← lent stop
  let values : Array Expr ← lent values
  if first > stop || stop > values.size then panicWith s!"invalid range for {name}"
  return putIn (← lent term) (stop - first) fun index =>
    values[if reversed then stop - 1 - index else first + index]!

@[export lean_expr_instantiate_range]
def putInOrder := putRange "Expr.instantiateRange" false

@[export lean_expr_instantiate_rev_range]
def putReversed := putRange "Expr.instantiateRevRange" true

@[export lean_expr_instantiate]
def putAll (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  return putIn (← lent term) values.size fun index => values[index]!

@[export lean_expr_instantiate_rev]
def putAllReversed (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  return putIn (← lent term) values.size fun index => values[values.size - 1 - index]!

/-! ## Abstraction -/

/-- The place of the last of the first `count` values that is the same free variable or metavariable. -/
def placeIn (values : @& Array Expr) (part : @& Expr) : Nat → Option Nat
  | 0 => none
  | count + 1 =>
    let same := match part, values[count]! with
      | .fvar a, .fvar b => a == b
      | .mvar a, .mvar b => a == b
      | _, _ => false
    if same then some count else placeIn values part count

def abstractFirst (term : @& Expr) (count : Nat) (values : Array Expr) : Expr :=
  if !term.hasFVar && !term.hasMVar then term else
  replaceBelow term fun part depth =>
    if !part.hasFVar && !part.hasMVar then some part else
    if part.isFVar || part.isMVar then
      (placeIn values part count).map fun place => .bvar (depth.toNat + count - place - 1)
    else none

@[export lean_expr_abstract_range]
def abstractRange (term count values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  return abstractFirst (← lent term) (min (← lent count) values.size) values

@[export lean_expr_abstract]
def abstractAll (term values : Address) : BaseIO Expr := do
  let values : Array Expr ← lent values
  return abstractFirst (← lent term) values.size values

/-! ## Looking for a part -/

@[inline] def orThen {σ α : Type} (first second : StateM σ (Option α)) : StateM σ (Option α) := do
  if let some found ← first then return found else second

/-- The first part that `test` finds, from the outside in and from left to right. The functions of an application with
several arguments are parts of their own only if `partials` says so; `head` marks one that is not. -/
@[specialize test] partial def findFrom (partials : Bool) (step : UInt32) (test : Expr → UInt32 → Expr.FindStep)
    (term : @& Expr) (depth : UInt32) (head : Bool := false) : StateM (Table Unit) (Option Expr) := do
  if let (true, .app function argument) := (head, term) then
    orThen (findFrom partials step test function depth true) (findFrom partials step test argument depth)
  else
  if isShared term then
    let key := keyOf term depth
    if (← get).contains key then return none
    modify (·.insert key ())
  match test term depth with
  | .found => return some term
  | .done => return none
  | .visit =>
    match term with
    | .mdata _ body | .proj _ _ body => findFrom partials step test body depth
    | .app function argument =>
      orThen (findFrom partials step test function depth !partials) (findFrom partials step test argument depth)
    | .lam _ type body _ | .forallE _ type body _ =>
      orThen (findFrom partials step test type depth) (findFrom partials step test body (depth + step))
    | .letE _ type value body _ =>
      orThen (findFrom partials step test type depth) <|
        orThen (findFrom partials step test value depth) (findFrom partials step test body (depth + step))
    | _ => return none

@[export lean_find_expr]
def find (test term : Address) : BaseIO (Option Expr) := do
  let test ← lent (α := Expr → Bool) test
  let term ← lent (α := Expr) term
  return findFrom true 0 (fun part _ => if test part then .found else .visit) term 0 |>.run' {} |>.run

instance : Nonempty Expr.FindStep := ⟨.done⟩

@[export lean_find_ext_expr]
def findStepwise (test term : Address) : BaseIO (Option Expr) := do
  let test ← lent (α := Expr → Expr.FindStep) test
  let term ← lent (α := Expr) term
  return findFrom false 0 (fun part _ => test part) term 0 |>.run' {} |>.run

def hasVariable (term : @& Expr) (index : Nat) : Bool :=
  if index ≥ term.looseBVarRange then false else
  let found := findFrom true 1 (term := term) (depth := 0) fun part depth =>
    let wanted := index + depth.toNat
    if wanted ≥ part.looseBVarRange then .done else
    match part with
    | .bvar index => if index == wanted then .found else .done
    | _ => .visit
  (found.run' {}).run.isSome

@[export lean_expr_has_loose_bvar]
def hasLooseVariable (term index : Address) : BaseIO Bool := do
  return hasVariable (← lent term) (← lent index)

end Runtime.Terms
