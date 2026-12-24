import wean.Kernel.Check

/-!
Declarations checked and added, as Lean's kernel does it (lean/src/kernel/environment.cpp, quot.cpp). A refused one adds
nothing.
-/

namespace Kernel
open Lean (Name)

def refuseRepeatedLevels : List Name → KernelM Unit
  | [] => return
  | parameter :: others => do
    if others.contains parameter then
      refuse s!"failed to add declaration to environment, duplicate universe level parameter: '{parameter}'"
    refuseRepeatedLevels others

def checkHeader (constant : Constant) : KernelM Unit := do
  refuseTwice constant.name
  refuseRepeatedLevels constant.parameters
  discard <| ensureSort (← check constant.type constant.parameters) constant.type

def checkValue (constant : Constant) (value : Term) : KernelM Unit := do
  let given ← check value constant.parameters
  unless ← isSame given constant.type do refuseFor (.valueType given)

/-- An axiom, a definition, a theorem or an opaque constant. -/
def declare (constant : Constant) : KernelM Unit := do
  -- an unsafe definition may name itself, so it is known before its value is checked
  let namesItself := constant.safety == .unsafe_ && constant.form matches .definition ..
  let isUnsafeAxiom := constant.safety == .unsafe_ && constant.form matches .assumption
  newChecker (if namesItself || isUnsafeAxiom then .unsafe_ else .safe)
  checkHeader constant
  if constant.form matches .proof _ then
    -- Lean's kernel copies a theorem once its type is checked, its level parameters too
    renew fun _ => true
    unless ← isProposition constant.type do refuseFor (.noProposition constant.type)
  if namesItself then
    addConstant constant
    newChecker .unsafe_
  if let some value := constant.form.value? then
    try checkValue constant value
    catch stop =>
      if namesItself then withdrawConstants (· == constant.name)
      throw stop
  unless namesItself do addConstant constant

/-- Definitions that may name each other, for which none of them may be safe. -/
def declareTogether (constants : List Constant) : KernelM Unit := do
  let wrong (why : String) := refuse s!"invalid mutual definition, {why}"
  let first :: _ := constants | refuse "invalid empty mutual definition"
  if first.safety == .safe then wrong "declaration is not tagged as unsafe/partial"
  newChecker first.safety
  let mut names := []
  for constant in constants do
    if constant.safety != first.safety then wrong "declarations must have the same safety annotation"
    if constant.parameters != first.parameters then
      wrong "declarations must have the same universe level parameters"
    if names.contains constant.name then wrong s!"duplicate declaration name '{constant.name}'"
    names := constant.name :: names
    checkHeader constant
  constants.forM addConstant
  newChecker first.safety
  try constants.forM fun constant => constant.form.value?.forM (checkValue constant)
  catch stop =>
    withdrawConstants names.contains
    throw stop

/-! ### Quotients -/

def proposition : KernelM Term := make (.sort .zero)
def addQuotient (name : Name) (parameters : List Name) (type : Term) : KernelM Unit :=
  addConstant { name, parameters, type, form := .quotient }

/-- Quotients speak of equality, so it has to be the one they mean. -/
def refuseOtherEquality : KernelM Unit := do
  let failed (why : String) := refuse s!"failed to initialize quot module, {why}"
  newChecker
  let equality ← constantNamed `Eq
  let .family family := equality.form | failed "environment does not have 'Eq' type"
  let [parameter] := equality.parameters | failed "unexpected number of universe params at 'Eq' type"
  let [constructor] := family.constructors | failed "unexpected number of constructors for 'Eq' type"
  let alpha ← newLocal (← make (.sort (.parameter parameter))) (implicitly `α)
  let relation ← arrow alpha (← arrow alpha (← proposition))
  if equality.type != (← functionOver #[alpha] relation) then failed "'Eq' has an expected type"
  let reflexivity ← constantNamed constructor
  let level := .parameter (reflexivity.parameters.headD .anonymous)
  let alpha ← newLocal (← make (.sort level)) (implicitly `α)
  let a ← newLocal alpha `a
  let equal ← applied (← make (.constant `Eq [level])) #[alpha, a, a]
  if reflexivity.type != (← functionOver #[alpha, a] equal) then failed "unexpected type for 'Eq' type constructor"

def declareQuotients : KernelM Unit := do
  refuseOtherEquality
  let u := `u
  let v := `v
  [`Quot, `Quot.mk, `Quot.lift, `Quot.ind].forM refuseTwice
  newChecker
  let alpha ← newLocal (← make (.sort (.parameter u))) (implicitly `α)
  let relation ← arrow alpha (← arrow alpha (← proposition))
  let r ← newLocal relation `r
  let quotientBy (r : Term) := do applied (← make (.constant `Quot [.parameter u])) #[alpha, r]
  let a ← newLocal alpha `a
  addQuotient `Quot [u] (← functionOver #[alpha, r] (← make (.sort (.parameter u))))
  addQuotient `Quot.mk [u] (← functionOver #[alpha, r, a] (← quotientBy r))
  let r ← newLocal relation (implicitly `r)
  let quotient ← quotientBy r
  let beta ← newLocal (← make (.sort (.parameter v))) (implicitly `β)
  let f ← newLocal (← arrow alpha beta) `f
  let b ← newLocal alpha `b
  let agree ← applied (← make (.constant `Eq [.parameter v])) #[beta, ← apply f a, ← apply f b]
  let respected ← functionOver #[a, b] (← arrow (← applied r #[a, b]) agree)
  addQuotient `Quot.lift [u, v]
    (← functionOver #[alpha, r, beta, f] (← arrow respected (← arrow quotient beta)))
  let motive ← newLocal (← arrow quotient (← proposition)) (implicitly `β)
  let made ← applied (← make (.constant `Quot.mk [.parameter u])) #[alpha, r, a]
  let q ← newLocal quotient `q
  let forEachMade ← functionOver #[a] (← apply motive made)
  let forEach ← functionOver #[q] (← apply motive q)
  addQuotient `Quot.ind [u] (← functionOver #[alpha, r, motive] (← make (.binder .pi `mk forEachMade (← lifted forEach 1))))
  modify ({ · with hasQuotients := true })

end Kernel
