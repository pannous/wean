import Kernel.State

/-!
Terms rebuilt with something put in place of something else: values for bound variables, bound variables for free ones,
levels for parameters (lean/src/kernel/instantiate.cpp, abstract.cpp).
-/

namespace Kernel
open Lean (Name)

/-- What the walk under way made of each part, by its dress, at each depth, given for something else. -/
def exchangeReplacements (other : Map (Nat × Nat) Term) : KernelM (Map (Nat × Nat) Term) := modifyGet fun state =>
  (state.replacements, { state with replacements := other })
def replacement? (term : Term) (depth : Nat) : KernelM (Option Term) :=
  return (← get).replacements.value? (term.dress, depth)
def addReplacement (term : Term) (depth : Nat) (made : Term) : KernelM Unit := modify fun state =>
  { state with replacements := state.replacements.add ((term.dress, depth), made) }

/-- The term with each part for which `change` gives a term replaced by it; `change` gets the count of binders above the
part. A shared part is met once, but for the function of an application: it is seldom shared where its arguments are not,
and those are met once. A flat one is made anew in less time than it is remembered. -/
@[specialize] partial def replaced [Monad m] [MonadLiftT KernelM m] (term : Term)
    (change : Term → Nat → m (Option Term)) : m Term := do
  -- a change may itself be a walk, so the walk around it gets its own replacements back
  let outer ← exchangeReplacements {}
  let made ← walk term 0
  discard <| exchangeReplacements outer
  return made
where
  @[specialize] walk (term : Term) (depth : Nat) (isFunction := false) : m Term := do
    if let some changed ← change term depth then return changed
    if term.form.isLeaf then return term
    if isFunction || term.form.isFlat then return ← rebuilt term depth
    if let some made ← replacement? term depth then return made
    let made ← rebuilt term depth
    addReplacement term depth made
    return made
  @[specialize] rebuilt (term : Term) (depth : Nat) : m Term := do
    match term.form with
    | .apply function argument => make (.apply (← walk function depth (isFunction := true)) (← walk argument depth))
    | form => make (← form.changed fun part under => walk part (depth + under))

/-- The term moved under `count` more binders. -/
def lifted (term : Term) (count : Nat) : KernelM Term := do
  if count == 0 || term.loose == 0 then return term
  replaced term fun part depth => do
    if part.loose ≤ depth then return part
    let .bound index := part.form | return none
    make (.bound (index + count))

/-- The values from `start` up to `stop` for the innermost bound variables, the last value for the innermost one. -/
def filled (term : Term) (values : Array Term) (start := 0) (stop := values.size) : KernelM Term := do
  let count := stop - start
  if term.loose == 0 || count == 0 then return term
  replaced term fun part depth => do
    if part.loose ≤ depth then return part
    let .bound index := part.form | return none
    if index - depth < count then lifted values[stop - 1 - (index - depth)]! depth else make (.bound (index - count))

def filledWith (term value : Term) : KernelM Term := filled term #[value]

/-- The first `count` free variables bound again, the last one innermost. -/
def closedOver (term : Term) (frees : Array Term) (count := frees.size) : KernelM Term := do
  if count == 0 || !term.holdsFree then return term
  let closed := frees.extract 0 count
  replaced term fun part depth => do
    if !part.holdsFree then return part
    let .free _ := part.form | return none
    match closed.idxOf? part with
    | some place => make (.bound (depth + count - 1 - place))
    | none => return part

/-- The constant's type, value or rule with these levels for its parameters. -/
def Constant.withLevels (constant : Constant) (part : Term) (levels : List Level) : KernelM Term := do
  if levels.isEmpty || !part.holdsParameter then return part
  let given := constant.parameters.zip levels
  let anew := (← get).checker.renewed constant.name
  replaced part fun part _ => do
    if !part.holdsParameter then return part
    match part.form with
    | .sort level => make (.sort (level.filled given anew))
    | .constant name levels => make (.constant name (levels.map (·.filled given anew)))
    | _ => return none

def Constant.typeWithLevels (constant : Constant) (levels : List Level) : KernelM Term :=
  constant.withLevels constant.type levels

/-- The body with the locals bound again, each by a binder of this kind, or by a let that is left out if nothing uses it. -/
def bindingLocals (kind : Binder) (locals : Array Term) (body : Term) : KernelM Term := do
  locals.size.foldRevM (init := ← closedOver body locals) fun place _ made => do
    let { type, value, label, .. } ← localOf locals[place]
    let type ← closedOver type locals place
    let some value := value | make (.binder kind label type made)
    -- filled with one thing and with another it is the same exactly if it has no place to fill
    let without ← filledWith made (← plain `Nat)
    if without == (← filledWith made (← plain `String)) then return without
    make (.letIn label type (← closedOver value locals place) made)

/-- The function type over these locals. -/
def functionOver (locals : Array Term) (result : Term) : KernelM Term := bindingLocals .pi locals result

/-- The type of the functions from a type to another; the argument has the name that Lean gives it. -/
def arrow (domain result : Term) : KernelM Term := do
  make (.binder .pi `a domain (← lifted result 1))

end Kernel
