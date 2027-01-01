import wean.Kernel.Substitute
import wean.Kernel.Numerals

/-!
The type checker: a term's type, its weak head normal form, and whether two terms are the same by definition
(lean/src/kernel/type_checker.cpp, inductive.h, quot.h). It asks in the order Lean's kernel asks: the order decides what
is found before the limits are reached.
-/

namespace Kernel
open Lean (Name)

/-- What one step of a comparison makes of two terms. -/
inductive Step where
  | settled (same : Bool) (left right : Term)
  /-- Undecided, but the sides are reduced further. -/
  | moved (left right : Term)
  /-- Undecided, and nothing is left to unfold. -/
  | stuck (left right : Term)
  deriving Inhabited

/-- The steps from one question whether the answer is still wanted to the next. -/
def stepsPerQuestion := 64

/-- A step, Lean's kernel's heartbeat: a type asked for, a head to be reduced, two terms to be compared. What is known already
counts too (`check_system` in lean/src/kernel/type_checker.cpp). -/
def beat (steps := 1) : KernelM Unit := do
  let before := (← get).steps
  let made := before + steps
  modify ({ · with steps := made })
  if (← read).mostSteps.any (made > ·) then giveUp .steps
  -- the first step asks too
  let asked (steps : Nat) := (steps + stepsPerQuestion - 1) / stepsPerQuestion
  if asked before != asked made && (← read).isInterrupted () then giveUp .interrupted

/-- A call the checker makes of itself. -/
@[inline] def deeper (call : KernelM α) : KernelM α := do
  let { depth, scope, .. } ← get
  if depth ≥ (← read).deepest then giveUp .depth
  modify ({ · with depth := depth + 1 })
  let made ← call
  modify ({ · with depth, scope })
  return made

def modifyFindings (change : Findings → Findings) : KernelM Unit := modify fun state =>
  { state with findings := change state.findings }

/-- Two terms in the order of their numbers, as sameness has no direction. -/
@[inline] def pairOf (left right : Term) : Term × Term :=
  let inOrder := left.number < right.number
  (if inOrder then left else right, if inOrder then right else left)

def checkLevel (level : Level) : KernelM Unit := do
  let some declared := (← get).checker.declaredLevels | return
  if let some missing := level.undeclared? declared then
    refuse s!"invalid reference to undefined universe level parameter '{missing}'"

/-- What the compiled code of a constant gives, on which `Lean.ofReduceBool` and `Lean.ofReduceNat` rest. -/
def nativeComputed? (term : Term) : KernelM (Option Term) := do
  let .apply function argument := term.form | return none
  let .constant name _ := argument.form | return none
  let { compiled, .. } ← read
  let given {α : Type} : Except String α → KernelM α
    | .ok value => pure value
    | .error why => giveUp (.other why)
  if function.isPlain `Lean.reduceBool then return some (← truth (← given (compiled.truth name)))
  if function.isPlain `Lean.reduceNat then return some (← natural (← given (compiled.number name)))
  return none

/-- What the kernel computes on numerals, and what it has of the operands. -/
inductive Operator where
  | successor
  | first (operation : NatOperation) (second : Term)
  | second (operation : NatOperation) (left : Nat)

/-- A term that waits for an operand. `normal`: what has been made of it. -/
structure Waiting where
  term : Term
  normal : Term
  operator : Operator

/-- Where the way to a normal form is. -/
inductive Turn where
  /-- The term's head is reduced; it may be computed. -/
  | reduced (term normal : Term)
  /-- It cannot be computed; it may be unfolded. -/
  | stuck (term normal : Term)
  /-- The term's normal form. -/
  | found (term made : Term)
  | known (made : Term)
  deriving Nonempty

/-- What one step makes of a term's head. -/
inductive HeadStep where
  /-- It is stuck. -/
  | none
  | moved (next : Term)
  /-- A lambda applied, its arguments filled in, `steps` of Lean's kernel later. -/
  | filled (next : Term) (steps : Nat := 0)
  deriving Inhabited

def HeadStep.ofOption : Option Term → HeadStep
  | some next => .moved next
  | .none => .none

/-- Notes that the head's rule or definition is used, for who wants to know. -/
def recordUnfolding (head : Term) : KernelM Unit := do
  unless (← read).diagnoses do return
  if let .constant name _ := head.form then
    modify fun state => { state with unfoldings := state.unfoldings.push name }

def isEagerReduction (term : Term) : Bool := term.head.isConstantNamed `eagerReduce && term.argumentCount == 2

def isConstructorApplied (term : Term) : KernelM Bool := do
  let .constant name _ := term.head.form | return false
  return (← constant? name).any (·.form matches .constructor _)

/-- The unfoldable constant a term is or applies, with as many levels as it declares, and its hint. -/
def unfoldable? (term : Term) : KernelM (Option (Constant × Hint)) := do
  let .constant name levels := term.head.form | return none
  let some constant := ← constant? name | return none
  if constant.parameters.length != levels.length then return none
  return constant.hint?.map (constant, ·)

/-- The function applied to the items; as many of its lambdas as there are items for are filled at once, without the
applications in between ever being made. -/
def filledOrApplied (function : Term) (items : Array Term) : KernelM Term := do
  let mut body := function
  let mut taken := 0
  while taken < items.size do
    let .binder .lambda _ _ inner := body.form | break
    body := inner
    taken := taken + 1
  applied (← filled body items 0 taken) items taken

/-- The two steps Lean's kernel takes to a lambda applied, where this one fills it in at once: to the application, to its head. -/
def stepsToLambda := 2

/-- What a definition or a rule of a recursor stands for, applied to the items, and the steps of Lean's kernel to there. -/
def putInPlace (value : Term) (items : Array Term) : KernelM (Term × Nat) :=
  return (← filledOrApplied value items, if value.isLambda && !items.isEmpty then stepsToLambda else 0)

/-- The head's value, or its rule for the constructor of this name, with the head's levels: made once. -/
@[inline] def leveledOnce (head : Term) (name : Name) (make : KernelM Term) : KernelM Term := do
  if let some known := (← get).findings.leveled.value? (head, name) then return known
  let made ← make
  modifyFindings fun findings => { findings with leveled := findings.leveled.add ((head, name), made) }
  return made

/-- The head's definition unfolded, and the steps of Lean's kernel to there. -/
def unfolded? (term : Term) : KernelM (Option (Term × Nat)) := do
  let some (constant, _) ← unfoldable? term | return none
  let head := term.head
  let .constant _ levels := head.form | return none
  recordUnfolding head
  let value ← leveledOnce head constant.name do constant.withLevels (← valueOf constant) levels
  putInPlace value term.arguments

/-- A lambda applied, reduced where that only drops arguments or picks one. -/
def betaIfCheap (term : Term) : KernelM Term := do
  let items := term.arguments
  let mut body := term.head
  let mut taken := 0
  while taken < items.size do
    let .binder .lambda _ _ inner := body.form | break
    body := inner
    taken := taken + 1
  if taken == 0 then return term
  if body.loose == 0 then return ← applied body items taken
  let .bound index := body.form | return term
  applied items[taken - 1 - index]! items taken

mutual

-- --- Types ---

/-- The level of the sort that `term` is, the type of `typed`. -/
partial def ensureSort (term typed : Term) : KernelM Level := do
  if let .sort level := term.form then return level
  let .sort level := (← whnf term).form | refuseFor (.noType typed)
  return level

partial def asFunctionType (type : Term) : KernelM Term := if type.form matches .binder .pi .. then return type else whnf type

/-- The domain and the body of a function type. -/
partial def ensurePi (term : Term) (why : Refusal) : KernelM (Term × Term) := do
  let .binder .pi _ domain body := (← asFunctionType term).form | refuseFor why
  return (domain, body)

/-- The level of the sort a type belongs to. -/
partial def sortOf (type : Term) : KernelM Level := do ensureSort (← infer type) type
partial def isProposition (type : Term) : KernelM Bool := do
  let sort ← infer type
  return (← ensureSort sort sort).isZero

/-- The term's type, the term taken to be well typed. -/
partial def infer (term : Term) : KernelM Term := typeOf term false

partial def typeOf (term : Term) (checking : Bool) : KernelM Term := do
  if term.loose > 0 then
    refuse "type checker does not support loose bound variables, replace them with free variables before invoking it"
  beat
  let { inferred, checked, .. } := (← get).findings
  if let some known := (if checking then checked else inferred).value? term then return known
  let type ← deeper (typeByForm term checking)
  modifyFindings fun findings =>
    if checking then { findings with checked := findings.checked.add (term, type) }
    else { findings with inferred := findings.inferred.add (term, type) }
  return type

partial def typeByForm (term : Term) (checking : Bool) : KernelM Term := do
  match term.form with
  | .apply function argument => if checking then checkedApplication term function argument else inferredApplication term
  | .constant name levels => constantType name levels checking
  | .free _ =>
    let found ← localOf term
    if let some why := found.untyped then refuse why
    return found.type
  | .binder .lambda .. => lambdaType term checking
  | .binder .pi .. => piType term checking
  | .letIn .. => letType term checking
  | .sort level =>
    if checking then checkLevel level
    make (.sort (.successor level))
  | .projection family field value => projectionType term family field value checking
  | .marked _ inner => typeOf inner checking
  | .natural value =>
    refuseLarge (sizeInBytes value)
    plain `Nat
  | .text _ => plain `String
  | .bound _ => refuse "a bound variable has no type"

partial def constantType (name : Name) (levels : List Level) (checking : Bool) : KernelM Term := do
  let constant ← constantNamed name
  let expected := constant.parameters.length
  if expected != levels.length then
    refuse s!"incorrect number of universe levels parameters for '{name}', #{expected} expected, #{levels.length} provided"
  if checking then
    match constant.safety, (← get).checker.safety with
    | .unsafe_, .safe | .unsafe_, .partial_ => refuse s!"invalid declaration, it uses unsafe declaration '{name}'"
    | .partial_, .safe => refuse s!"invalid declaration, safe declaration must not contain partial declaration '{name}'"
    | _, _ => levels.forM checkLevel
  constant.typeWithLevels levels

partial def lambdaType (term : Term) (checking : Bool) : KernelM Term := do
  let mut locals := #[]
  let mut body := term
  repeat
    let .binder .lambda label domain inner := body.form | break
    let domain ← filled domain locals
    if checking then discard <| ensureSort (← typeOf domain true) domain
    locals := locals.push (← newLocal domain label)
    body := inner
  functionOver locals (← betaIfCheap (← typeOf (← filled body locals) checking))

partial def piType (term : Term) (checking : Bool) : KernelM Term := do
  let mut locals := #[]
  let mut domainLevels := []
  let mut body := term
  repeat
    let .binder .pi label domain inner := body.form | break
    let domain ← filled domain locals
    domainLevels := (← ensureSort (← typeOf domain checking) domain) :: domainLevels
    locals := locals.push (← newLocal domain label)
    body := inner
  let result ← filled body locals
  let level ← ensureSort (← typeOf result checking) result
  make (.sort (domainLevels.foldl (fun level domain => domain.ofFunction level) level))

partial def letType (term : Term) (checking : Bool) : KernelM Term := do
  let mut locals := #[]
  let mut body := term
  repeat
    let .letIn label type value inner := body.form | break
    let type ← filled type locals
    let value ← filled value locals
    if checking then
      discard <| ensureSort (← typeOf type true) type
      let given ← typeOf value true
      unless ← isSame given type do refuseFor (.letType label.name given type)
    locals := locals.push (← newLocal type label value)
    body := inner
  functionOver locals (← betaIfCheap (← typeOf (← filled body locals) checking))

partial def checkedApplication (term function argument : Term) : KernelM Term := do
  let functionType ← typeOf function true
  let (domain, body) ← ensurePi functionType (.noFunction term)
  let argumentType ← typeOf argument true
  let before := (← get).checker.eager
  if isEagerReduction argument then modifyChecker ({ · with eager := true })
  let fits ← isSame argumentType domain
  modifyChecker ({ · with eager := before })
  unless fits do refuseFor (.argumentType term (← asFunctionType functionType) argumentType)
  filledWith body argument

partial def inferredApplication (term : Term) : KernelM Term := do
  let items := term.arguments
  let mut type ← infer term.head
  -- the arguments before this place are filled in already
  let mut start := 0
  for place in [0:items.size] do
    if let .binder .pi _ _ body := type.form then
      type := body
    else
      type := (← ensurePi (← filled type items start place) (.noFunction term)).2
      start := place
  filled type items start

partial def projectionType (term : Term) (name : Name) (field : Nat) (value : Term) (checking : Bool) : KernelM Term := do
  let invalid := .projection term
  let type ← whnf (← typeOf value checking)
  let items := type.arguments
  let .constant family levels := type.head.form | refuseFor invalid
  if field > mostCount || family != name then refuseFor invalid
  let some facts ← familyNamed? family | refuseFor invalid
  let [constructor] := facts.constructors | refuseFor invalid
  if items.size != facts.parameters + facts.indices then refuseFor invalid
  let mut rest ← (← constantNamed constructor).typeWithLevels levels
  for item in items.extract 0 facts.parameters do
    rest ← filledWith (← ensurePi rest invalid).2 item
  let inProposition ← isProposition type
  for place in [0:field] do
    let (domain, body) ← ensurePi rest invalid
    if body.loose > 0 then
      if inProposition && !(← isProposition domain) then refuseFor invalid
      rest ← filledWith body (← make (.projection name place value))
    else
      rest := body
  let (fieldType, _) ← ensurePi rest invalid
  if inProposition && !(← isProposition fieldType) then refuseFor invalid
  return fieldType

-- --- Weak head normal form ---

/-- The head reduced without unfolding definitions; what a `cheap` projection projects is not unfolded either.
`filled`: the term is a lambda applied whose arguments are filled in. What begins with a constant is remembered only then:
Lean's `whnf_core` knows the lambda applied, but reduces each recursor anew, and each time counts as an unfolding. It gives the
steps Lean's kernel takes from the lambda to here, which what is known saves. -/
partial def whnfCore (term : Term) (cheap := false) (filled : Option Nat := none) : KernelM Term := do
  beat
  match term.form with
  | .marked _ inner => whnfCore inner cheap filled
  | .free _ => if (← localOf term).value.isSome then remembered else asItIs
  | .letIn .. | .projection .. => remembered
  | .apply .. => if filled.isSome || !term.head.isConstant then remembered else further
  | _ => asItIs
where
  stepsToHere : KernelM Unit := do if let some steps := filled then unless steps == 0 do beat steps
  asItIs : KernelM Term := do
    stepsToHere
    return term
  further : KernelM Term := deeper do
    stepsToHere
    match ← headStep term cheap with
    | .none => return term
    | .moved next => whnfCore next cheap
    | .filled next steps => whnfCore next cheap (filled := some steps)
  remembered : KernelM Term := do
    if let some known := (← get).findings.heads.value? term then return known.inDressOf term
    let normal ← further
    unless cheap do modifyFindings fun findings => { findings with heads := findings.heads.add (term, normal) }
    return normal

/-- The head one step on. -/
partial def headStep (term : Term) (cheap : Bool) : KernelM HeadStep := do
  match term.form with
  | .free _ => return .ofOption (← localOf term).value
  | .letIn _ _ value body => return .moved (← filledWith body value)
  | .projection family field value =>
    return .ofOption (← fieldOf? (← if cheap then whnfCore value cheap else whnf value) family field)
  | _ =>
    let head ← whnfCore term.head cheap
    let items := term.arguments
    if head.isLambda then return .filled (← filledOrApplied head items)
    if head != term.head then return .moved (← applied head items)
    let some (made, steps) ← recursionStep head items | return .none
    recordUnfolding head
    return .filled made steps

/-- The field of a structure's constructor applied, none if the term is no such thing. -/
partial def fieldOf? (term : Term) (family : Name) (field : Nat) : KernelM (Option Term) := do
  let made ← match term.form with
    | .text value => whnf (← textAsConstructor value)
    | _ => pure term
  let .constant name _ := made.head.form | return none
  let some constructor ← constructorNamed? name | return none
  if constructor.family != family then return none
  return made.arguments[constructor.parameters + field]?

/-- A quotient's or an inductive type's recursor one step on. -/
partial def recursionStep (head : Term) (items : Array Term) : KernelM (Option (Term × Nat)) := do
  let .constant name levels := head.form | return none
  let { hasQuotients, .. } ← get
  if hasQuotients && name == `Quot.lift then return ← quotientStep items 5
  if hasQuotients && name == `Quot.ind then return ← quotientStep items 4
  let some constant := ← constant? name | return none
  let .recursor recursor := constant.form | return none
  recursorStep head constant levels recursor items

/-- `major`: the place of the quotient's value among the arguments. -/
partial def quotientStep (items : Array Term) (major : Nat) : KernelM (Option (Term × Nat)) := do
  let functionPlace := 3
  let some value := items[major]? | return none
  let made ← whnf value
  let .apply _ represented := made.form | return none
  unless made.head.isConstantNamed `Quot.mk && made.argumentCount == 3 do return none
  return some (← applied (← apply items[functionPlace]! represented) items (major + 1), 0)

partial def recursorStep (head : Term) (constant : Constant) (levels : List Level) (recursor : Recursor) (items : Array Term) :
    KernelM (Option (Term × Nat)) := do
  let some major := items[recursor.majorPlace]? | return none
  let major ← if recursor.byTypeAlone then constructorByType major recursor else pure major
  let major ← whnf major
  let major ← match major.form with
    | .natural value => naturalAsConstructor value
    | .text value => whnf (← textAsConstructor value)
    | _ => structureExpanded major recursor.family
  let .constant constructor _ := major.head.form | return none
  let some rule := recursor.rules.find? (·.constructor == constructor) | return none
  let given := major.arguments
  if rule.fields > given.size || levels.length != constant.parameters.length then return none
  let value ← leveledOnce head constructor (constant.withLevels rule.value levels)
  let before := items.extract 0 (recursor.parameters + recursor.motives + recursor.minors)
  let fields := given.extract (given.size - rule.fields) given.size
  putInPlace value (before ++ fields ++ items.extract (recursor.majorPlace + 1) items.size)

/-- For a type with one possible value, equality above all: the constructor by the type alone, if the types agree. -/
partial def constructorByType (term : Term) (recursor : Recursor) : KernelM Term := do
  let type ← whnf (← infer term)
  let .constant name levels := type.head.form | return term
  if name != recursor.family then return term
  let some family ← familyNamed? name | return term
  let constructor :: _ := family.constructors | return term
  let made ← applied (← make (.constant constructor levels)) (type.arguments.extract 0 recursor.parameters)
  return if ← isSame type (← infer made) then made else term

/-- A structure's value that is no constructor written as its constructor applied to its fields, outside propositions. -/
partial def structureExpanded (term : Term) (name : Name) : KernelM Term := do
  let some (constructor, facts) ← structureConstructor? name | return term
  if ← isConstructorApplied term then return term
  let type ← whnf (← infer term)
  let .constant family levels := type.head.form | return term
  if family != name || (← isProposition type) then return term
  let mut made ← applied (← make (.constant constructor levels)) (type.arguments.extract 0 facts.parameters)
  for field in [0:facts.fields] do
    made ← apply made (← make (.projection name field term))
  return made

/-- The normal form of a term that has nothing to reduce, or whose normal form is known. -/
partial def normalKnown? (term : Term) : KernelM (Option Term) := do
  match term.form with
  | .sort _ | .binder .pi .. | .natural _ | .text _ | .bound _ => return some term
  | .free _ => if (← localOf term).value.isNone then return some term
  | _ => pure ()
  let some known := (← get).findings.normals.value? term | return none
  return some (known.inDressOf term)

/-- The operands of what the kernel computes may lie a million deep within each other (`succ` of `succ` of …), so what asks
for one waits in a list and not in a call. -/
partial def whnf (term : Term) : KernelM Term := do
  if let some known ← normalKnown? term then return known
  let mut waiting : List Waiting := []
  let mut turn := Turn.reduced term (← whnfCore term)
  repeat
    match turn with
    | .reduced term normal =>
      if let some computed ← nativeComputed? normal then turn := .found term computed
      else if let some (operand, operator) ← firstOperand? normal then
        waiting := { term, normal, operator } :: waiting
        turn ← asked operand
      else turn := .stuck term normal
    | .stuck term normal =>
      if let some (next, steps) ← unfolded? normal then
        turn := .reduced term (← whnfCore next (filled := if normal.isApply then some steps else none))
      else turn := .found term normal
    | .found term made =>
      modifyFindings fun findings => { findings with normals := findings.normals.add (term, made) }
      turn := .known made
    | .known made =>
      let asking :: others := waiting | return made
      waiting := others
      let { term, normal, operator } := asking
      match operator, made.numeral? with
      | _, none => turn := .stuck term normal
      | .successor, some value => turn := .found term (← sized (value + 1))
      | .first operation second, some left =>
        waiting := { asking with operator := .second operation left } :: waiting
        turn ← asked second
      | .second operation left, some right => turn := .found term (← operation.computed left right)
  return term
where
  asked (operand : Term) : KernelM Turn := do
    if let some known ← normalKnown? operand then return .known known
    return .reduced operand (← whnfCore operand)

/-- What has to be a numeral for the kernel to compute the term. -/
partial def firstOperand? (term : Term) : KernelM (Option (Term × Operator)) := do
  let .apply function argument := term.form | return none
  unless (← get).checker.computes do return none
  match function.form with
  | .constant .. => return if function.isPlain `Nat.succ then some (argument, .successor) else none
  | .apply operator first =>
    let .constant name [] := operator.form | return none
    let some operation := NatOperation.named? name | return none
    return some (first, .first operation argument)
  | _ => return none

/-- The value of a function on numerals that Lean's kernel computes itself. -/
partial def natComputed? (term : Term) : KernelM (Option Term) := do
  let some (operand, operator) ← firstOperand? term | return none
  let some first := (← whnf operand).numeral? | return none
  match operator with
  | .successor => sized (first + 1)
  | .first operation second =>
    let some second := (← whnf second).numeral? | return none
    operation.computed first second
  | .second operation left => operation.computed left first

-- --- Sameness by definition ---

partial def isSame (left right : Term) : KernelM Bool := do
  let same ← isSameCore left right
  if same && left != right then
    modifyFindings fun findings => { findings with samePairs := findings.samePairs.including (pairOf left right) }
  return same

partial def isSameCore (left right : Term) : KernelM Bool := do
  beat
  if left == right then return true
  deeper (compared left right)

partial def compared (left right : Term) : KernelM Bool := do
  if let some same ← quicklySame? left right then return same
  if right.isPlain `Bool.true && ((← get).checker.eager || !left.holdsFree) then
    if (← whnf left).isPlain `Bool.true then return true
  let one ← whnfCore left (cheap := true)
  let other ← whnfCore right (cheap := true)
  if one != left || other != right then
    if let some same ← quicklySame? one other then return same
  if let some same ← sameAsProofs? one other then return same
  match ← unfoldedWhile one other with
  | .settled same .. => return same
  | .stuck one other | .moved one other =>
    if one == other then return true
    match one.form, other.form with
    | .constant name levels, .constant otherName otherLevels =>
      if name == otherName && sameLevels levels otherLevels then return true
    | .projection family field value, .projection otherFamily otherField otherValue =>
      if family == otherFamily && field == otherField then
        if ← sameProjected value otherValue family field then return true
    | _, _ => pure ()
    let newOne ← whnfCore one
    let newOther ← whnfCore other
    if newOne != one || newOther != other then return ← isSameCore newOne newOther
    if ← sameApplications one other <||> sameByEta one other <||> sameByEta other one then return true
    if ← sameAsStructure one other <||> sameAsStructure other one then return true
    if let some same ← sameAsText? one other then return same
    if let some same ← sameAsText? other one then return same
    sameAsUnits one other

/-- What the forms of both decide at once. -/
partial def quicklySame? (left right : Term) : KernelM (Option Bool) := do
  if left == right || (← get).findings.samePairs.contains (pairOf left right) then return some true
  match left.form, right.form with
  | .binder kind .., .binder otherKind .. => if kind == otherKind then sameBinders left right kind else return none
  | .marked _ one, .marked _ other => isSame one other
  | .sort one, .sort other => return some (one.same other)
  | .natural _, .natural _ | .text _, .text _ => return some false
  | _, _ => return none

partial def sameBinders (left right : Term) (kind : Binder) : KernelM Bool := do
  let mut locals := #[]
  let mut one := left
  let mut other := right
  repeat
    let .binder oneKind _ oneDomain oneBody := one.form | break
    let .binder otherKind label otherDomain otherBody := other.form | break
    unless oneKind == kind && otherKind == kind do break
    let domain ← filled otherDomain locals
    if oneDomain != otherDomain then
      unless ← isSame (← filled oneDomain locals) domain do return false
    locals := locals.push (← newLocal domain label)
    one := oneBody
    other := otherBody
  isSame (← filled one locals) (← filled other locals)

/-- Two proofs are the same if what they prove is. -/
partial def sameAsProofs? (left right : Term) : KernelM (Option Bool) := do
  let leftType ← infer left
  unless ← isProposition leftType do return none
  isSame leftType (← infer right)

/-- Definitions unfolded on both sides until it is settled or nothing is left to unfold. -/
partial def unfoldedWhile (left right : Term) : KernelM Step := do
  if let some same ← sameSuccessors? left right then return .settled same left right
  if (← get).checker.eager || !(left.holdsFree || right.holdsFree) then
    if let some computed ← natComputed? left then return .settled (← isSameCore computed right) left right
    if let some computed ← natComputed? right then return .settled (← isSameCore left computed) left right
  if let some computed ← nativeComputed? left then return .settled (← isSameCore computed right) left right
  if let some computed ← nativeComputed? right then return .settled (← isSameCore left computed) left right
  match ← unfoldingStep left right with
  | .moved left right => unfoldedWhile left right
  | ended => return ended

partial def sameSuccessors? (left right : Term) : KernelM (Option Bool) := do
  if left.numeral? == some 0 && right.numeral? == some 0 then return some true
  let some one ← predecessor? left | return none
  let some other ← predecessor? right | return none
  isSameCore one other

/-- A projection applied, reduced; none if the term is no projection or stays as it is. -/
partial def projectionReduced? (term : Term) : KernelM (Option Term) := do
  unless term.head.form matches .projection .. do return none
  let reduced ← whnfCore term
  return if reduced == term then none else some reduced

/-- One definition unfolded, that of the greater height. -/
partial def unfoldingStep (left right : Term) : KernelM Step := do
  let unfolded (term : Term) : KernelM Term := do
    let some (value, steps) ← unfolded? term | return term
    whnfCore value (cheap := true) (filled := if term.isApply then some steps else none)
  let (newLeft, newRight) ← match ← unfoldable? left, ← unfoldable? right with
    | none, none => return .stuck left right
    | some _, none =>
      match ← projectionReduced? right with
      | some reduced => pure (left, reduced)
      | none => pure (← unfolded left, right)
    | none, some _ =>
      match ← projectionReduced? left with
      | some reduced => pure (reduced, right)
      | none => pure (left, ← unfolded right)
    | some (one, hint), some (other, otherHint) =>
      match compare hint otherHint with
      | .gt => pure (← unfolded left, right)
      | .lt => pure (left, ← unfolded right)
      | .eq =>
        if one.name == other.name && hint matches .height _ && left.isApply && right.isApply then
          if ← sameByArguments left right then return .settled true left right
        pure (← unfolded left, ← unfolded right)
  match ← quicklySame? newLeft newRight with
  | some same => return .settled same newLeft newRight
  | none => return .moved newLeft newRight

/-- One definition applied twice: the same by its arguments alone. That it is not is remembered. -/
partial def sameByArguments (left right : Term) : KernelM Bool := do
  let pair := pairOf left right
  if (← get).findings.differentPairs.contains pair then return false
  if let .constant _ levels := left.head.form then
    if let .constant _ otherLevels := right.head.form then
      if sameLevels levels otherLevels then
        if ← sameArguments left right then return true
  modifyFindings fun findings => { findings with differentPairs := findings.differentPairs.including pair }
  return false

/-- Compared from the last argument to the first. -/
partial def sameArguments (left right : Term) : KernelM Bool := do
  match left.form, right.form with
  | .apply function argument, .apply otherFunction otherArgument =>
    isSame argument otherArgument <&&> sameArguments function otherFunction
  | .apply .., _ | _, .apply .. => return false
  | _, _ => return true

partial def sameProjected (left right : Term) (family : Name) (field : Nat) : KernelM Bool := do
  match ← unfoldingStep left right with
  | .moved left right => sameProjected left right family field
  | .settled true .. => return true
  | .settled false left right | .stuck left right =>
    if field ≤ mostCount then
      if let some one ← fieldOf? left family field then
        if let some other ← fieldOf? right family field then return ← isSameCore one other
    isSameCore left right

partial def sameApplications (left right : Term) : KernelM Bool := do
  unless left.isApply && right.isApply do return false
  unless ← isSame left.head right.head do return false
  let ones := left.arguments
  let others := right.arguments
  if ones.size != others.size then return false
  (ones.zip others).allM fun (one, other) => isSame one other

/-- A lambda and a function that is none. -/
partial def sameByEta (left right : Term) : KernelM Bool := do
  unless left.isLambda && !right.isLambda do return false
  let .binder .pi label domain _ := (← whnf (← infer right)).form | return false
  isSame left (← make (.binder .lambda label domain (← apply right (← make (.bound 0)))))

/-- A value and a structure's constructor applied to each of that value's fields. -/
partial def sameAsStructure (left right : Term) : KernelM Bool := do
  let .constant name _ := right.head.form | return false
  let some constructor ← constructorNamed? name | return false
  let items := right.arguments
  if items.size != constructor.parameters + constructor.fields then return false
  if (← structureConstructor? constructor.family).isNone then return false
  unless ← isSame (← infer left) (← infer right) do return false
  constructor.fields.allM fun field _ => do
    isSame (← make (.projection constructor.family field left)) items[constructor.parameters + field]!

partial def sameAsText? (left right : Term) : KernelM (Option Bool) := do
  let .text value := left.form | return none
  let .apply function _ := right.form | return none
  unless function.isPlain `String.ofList do return none
  isSameCore (← whnf (← textAsConstructor value)) right

/-- Two values of a structure without fields. -/
partial def sameAsUnits (left right : Term) : KernelM Bool := do
  let type ← whnf (← infer left)
  let .constant name _ := type.head.form | return false
  let some (_, constructor) ← structureConstructor? name | return false
  if constructor.fields != 0 then return false
  isSameCore type (← infer right)

end

/-- The term's type, every part of the term checked; only these levels may be named. -/
def check (term : Term) (declared : List Name) : KernelM Term := do
  modifyChecker ({ · with declaredLevels := some declared })
  let type ← typeOf term true
  modifyChecker ({ · with declaredLevels := none })
  return type

/-- Pairs of numerals on which a function's own definition has to give what the kernel computes for its name. -/
def samples := [(0, 0), (0, 3), (3, 0), (2, 3), (3, 3), (7, 2)]

/-- The samples on which the function defined gives something else than the kernel computes for its name; none for other
names. -/
def oddSamples (name : Name) : KernelM (List (Nat × Nat)) := do
  let some operation := NatOperation.named? name | return []
  let function ← plain name
  samples.filterM fun (left, right) => do
    newChecker
    startSteps
    modifyChecker ({ · with computes := false })
    let computed ← operation.computed left right
    try return !(← isSame (← applied function #[← natural left, ← natural right]) computed) catch _ => return true

end Kernel
