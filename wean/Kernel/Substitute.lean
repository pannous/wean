import wean.Kernel.State

/-!
Terms rebuilt with something put in place of something else: values for bound variables, bound variables for free ones,
levels for parameters (lean/src/kernel/instantiate.cpp, abstract.cpp).
-/

namespace Kernel
open Lean (Name)

/-- What the walk under way made of each part at each depth, given for something else. -/
def exchangeReplacements (other : Table Replacement) : KernelM (Table Replacement) := modifyGet fun state =>
  (state.replacements, { state with replacements := other })
@[inline] def replacement? (term : Term) (depth : Nat) : KernelM (Option Term) := do
  let known := (← get).replacements.findWhere? (hash (term.dress, depth)) fun known =>
    known.dress == term.dress && known.depth == depth
  return known.map Replacement.made
def addReplacement (term : Term) (depth : Nat) (made : Term) : KernelM Unit := modify fun state =>
  { state with replacements := state.replacements.add { dress := term.dress, depth, made } }

/-- A term of so few parts is made anew in less time than it is remembered. -/
def mostRemade : UInt32 := 24

/-- The term with each part for which `change` gives a term replaced by it. Both functions get the count of binders above
the part; where a part is not `touched`, nothing in it is looked at. A shared part is met once, but for the function of an
application: it is seldom shared where its arguments are not, and those are met once. -/
@[specialize] partial def replaced [Monad m] [MonadLiftT KernelM m] (term : Term)
    (change : Term → Nat → m (Option Term)) (touched : Term → Nat → Bool := fun _ _ => true) : m Term := do
  if term.size ≤ mostRemade then return ← walk term 0
  -- a change may itself be a walk, so the walk around it gets its own replacements back
  let outer ← exchangeReplacements {}
  let made ← walk term 0
  discard <| exchangeReplacements outer
  return made
where
  @[specialize] walk (term : Term) (depth : Nat) (isFunction := false) : m Term := do
    if !touched term depth then return term
    if let some changed ← change term depth then return changed
    if term.isLeaf then return term
    if isFunction || term.size ≤ mostRemade then return ← rebuilt term depth
    if let some made ← replacement? term depth then return made
    let made ← rebuilt term depth
    addReplacement term depth made
    return made
  @[specialize] rebuilt (term : Term) (depth : Nat) : m Term := do
    match term.form with
    | .apply function argument =>
      -- asked here, as most are untouched on one side
      match touched function depth, touched argument depth with
      | true, true => apply (← walk function depth (isFunction := true)) (← walk argument depth)
      | true, false => apply (← walk function depth (isFunction := true)) argument
      | false, true => apply function (← walk argument depth)
      | false, false => return term
    | form => make (← form.changed fun part under => walk part (depth + under))

/-- Whether a variable in the part is bound further out than by the binders above it. -/
@[inline] def isLoose (part : Term) (depth : Nat) : Bool := part.loose > depth

/-- The term moved under `count` more binders. -/
def lifted (term : Term) (count : Nat) : KernelM Term := do
  if count == 0 || term.loose == 0 then return term
  replaced term (touched := isLoose) fun part _ => do
    let .bound index := part.form | return none
    make (.bound (index + count))

/-- The values from `start` up to `stop` for the innermost bound variables, the last value for the innermost one. -/
def filled (term : Term) (values : Array Term) (start := 0) (stop := values.size) : KernelM Term := do
  let count := stop - start
  if term.loose == 0 || count == 0 then return term
  replaced term (touched := isLoose) fun part depth => do
    let .bound index := part.form | return none
    if index - depth < count then lifted values[stop - 1 - (index - depth)]! depth else make (.bound (index - count))

def filledWith (term value : Term) : KernelM Term := filled term #[value]

/-- The first `count` free variables bound again, the last one innermost. -/
def closedOver (term : Term) (frees : Array Term) (count := frees.size) : KernelM Term := do
  if count == 0 || !term.holdsFree then return term
  let closed := frees.extract 0 count
  replaced term (touched := fun part _ => part.holdsFree) fun part depth => do
    let .free _ := part.form | return none
    match closed.idxOf? part with
    | some place => make (.bound (depth + count - 1 - place))
    | none => return part

/-- The constant's type, value or rule with these levels for its parameters. -/
def Constant.withLevels (constant : Constant) (part : Term) (levels : List Level) : KernelM Term := do
  if levels.isEmpty || !part.holdsParameter then return part
  let given := constant.parameters.zip levels
  let anew := (← get).checker.renewed constant.name
  replaced part (touched := fun part _ => part.holdsParameter) fun part _ => do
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
