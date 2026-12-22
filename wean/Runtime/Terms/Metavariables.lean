import Runtime.Terms.Replace
import Runtime.Terms.Compare
import Lean.MetavarContext

/-!
Assigned metavariables replaced by their values (`library/instantiate_mvars.cpp`).

A metavariable is assigned directly, or delayed: then it stands for the value of a second one, its pending one, with free
variables replaced by the arguments that follow. Two passes keep the work linear in the number of different parts:

- the first replaces those that are assigned directly, and writes what it finds back into their assignments;
- the second replaces the delayed ones whose value holds no unassigned metavariable any more. Values are entered with a
  substitution that grows from one delayed metavariable to the next, so that a chain of them is walked once.
-/

namespace Runtime.Terms
open Lean

/-! ## Levels -/

/-- A level and how many successors are taken of it. -/
def offsetOf : Level → Nat → Level × Nat
  | .succ level, count => offsetOf level (count + 1)
  | level, count => (level, count)

@[inline] def isNumeral (level : Level) : Bool := (offsetOf level 0).1.isZero

def simpleMax (a b : Level) : Level :=
  if isNumeral a && isNumeral b then if a.depth ≥ b.depth then a else b else
  if a == b || b.isZero then a else
  if a.isZero then b else
  let holds (whole part : Level) := match whole with
    | .max left right => left == part || right == part
    | _ => false
  if holds b a then b else
  if holds a b then a else
  let (base, count) := offsetOf a 0
  let (base', count') := offsetOf b 0
  if base == base' then if count > count' then a else b else .max a b

def simpleImax (a b : Level) : Level :=
  if b.isNeverZero then simpleMax a b else
  if b.isZero || a.isZero || a == .succ .zero then b else
  if a == b then a else .imax a b

structure LevelState where
  context : MetavarContext
  known : Table Level := {}
  /-- Values that were overwritten and whose places are still keys. -/
  kept : Array Level := #[]

partial def fillLevel (level : @& Level) : StateM LevelState Level := do
  if !level.hasMVar then return level
  if let .mvar id := level then
    let some value := getLevelMVarAssignmentExp (← get).context id | return level
    if !value.hasMVar then return value
    let filled ← fillLevel value
    unless samePlace value filled do
      modify fun state =>
        { state with kept := state.kept.push value, context := assignLevelMVarExp state.context id filled }
    return filled
  let key := keyOf level
  let shared := isShared level
  if shared then
    if let some filled := (← get).known.find? key then return filled
  let filled ← match level with
    | .succ part =>
      let part' ← fillLevel part
      pure <| if samePlace part part' then level else .succ part'
    | .max a b => both level a b simpleMax
    | .imax a b => both level a b simpleImax
    | _ => pure level
  if shared then modify fun state => { state with known := state.known.insert key filled }
  return filled
where
  both (level a b : @& Level) (make : Level → Level → Level) : StateM LevelState Level := do
    let a' ← fillLevel a
    let b' ← fillLevel b
    return if samePlace a a' && samePlace b b' then level else make a' b'

/-! ## Applications -/

/-- Applies a function to the arguments from the last `count` of `reversed` on, which are in reversed order. -/
@[inline] def applyReversed (function : Expr) (count : Nat) (reversed : Array Expr) : Expr :=
  count.fold (init := function) fun index _ function => .app function reversed[count - 1 - index]!

/-- Applies a function to `count` arguments in reversed order, and computes what is then a redex at the head. -/
partial def applyBeta (function : Expr) (count : Nat) (reversed : Array Expr) : Expr :=
  if count == 0 then function else step function 0
where
  /-- `taken` binders are passed whose arguments are to be put in. -/
  step (function : Expr) (taken : Nat) : Expr :=
    let filled (body : Expr) (taken : Nat) := answerOf <| putIn body taken fun index => reversed[count - taken + index]!
    let stop (_ : Unit) := applyReversed (filled function taken) (count - taken) reversed
    match function with
    | .lam _ _ body _ => if taken + 1 < count then step body (taken + 1) else filled body count
    | .letE _ _ value body _ => if taken < count then step (answerOf <| putIn body 1 fun _ => value) taken else stop ()
    | .mdata _ body => step body taken
    | _ => stop ()

/-! ## First pass: what is assigned directly -/

structure DirectState where
  levels : LevelState
  known : Table Expr := {}
  kept : Array Expr := #[]
  done : Std.HashSet MVarId := {}
  /-- Whether a delayed metavariable was met whose pending one is assigned. -/
  hasDelayed : Bool := false

abbrev Direct := StateM DirectState

@[inline] def fillLevelDirect (level : Level) : Direct Level :=
  modifyGet fun state =>
    let levels := state.levels
    let state := { state with levels := { context := {} } }
    let (level, levels) := (fillLevel level).run levels
    (level, { state with levels })

mutual
partial def fillDirect (term : @& Expr) : Direct Expr := do
  if !term.hasMVar then return term
  if let .mvar id := term then
    if let some value ← valueOf id then return value
    notePending id
    return term
  let key := keyOf term
  let shared := isShared term
  if shared then
    if let some filled := (← get).known.find? key then return filled
  let filled ← match term with
    | .sort level => pure <| term.updateSort! (← fillLevelDirect level)
    | .const _ levels =>
      let levels' ← levels.mapM fillLevelDirect
      let same := (levels.zip levels').all fun (a, b) => samePlace a b
      pure <| if same then term else term.updateConst! levels'
    | .mdata _ body => pure <| term.updateMData! (← fillDirect body)
    | .proj _ _ body => pure <| term.updateProj! (← fillDirect body)
    | .app .. => applicationDirect term
    | .lam _ type body _ => pure <| term.updateLambdaE! (← fillDirect type) (← fillDirect body)
    | .forallE _ type body _ => pure <| term.updateForallE! (← fillDirect type) (← fillDirect body)
    | .letE _ type value body _ =>
      pure <| term.updateLetE! (← fillDirect type) (← fillDirect value) (← fillDirect body)
    | _ => pure term
  if shared then modify fun state => { state with known := state.known.insert key filled }
  return filled

/-- The value of a metavariable that is assigned directly; it is written back when it was filled. -/
partial def valueOf (id : MVarId) : Direct (Option Expr) := do
  let some value := (← get).levels.context.getExprAssignmentExp id | return none
  if !value.hasMVar || (← get).done.contains id then return value
  modify fun state => { state with done := state.done.insert id }
  let filled ← fillDirect value
  unless samePlace value filled do
    modify fun state =>
      let levels := state.levels
      let state := { state with levels := { context := {} } }
      { state with
        kept := state.kept.push value
        levels := { levels with context := assignExp levels.context id filled } }
  return some filled

partial def notePending (id : MVarId) : Direct Unit := do
  if let some delayed := (← get).levels.context.getDelayedMVarAssignmentExp id then
    if (← valueOf delayed.mvarIdPending).isSome then modify fun state => { state with hasDelayed := true }

partial def applicationDirect (term : @& Expr) : Direct Expr := do
  if let .mvar id := term.getAppFn then
    if let some value ← valueOf id then
      let reversed ← argumentsDirect term #[]
      return applyBeta value reversed.size reversed
    notePending id
  spineDirect term

partial def argumentsDirect (term : @& Expr) (reversed : Array Expr) : Direct (Array Expr) := do
  let .app function argument := term | return reversed
  argumentsDirect function (reversed.push (← fillDirect argument))

/-- An application part by part: its beginnings stay the same objects when nothing in them changes. -/
partial def spineDirect (term : @& Expr) : Direct Expr := do
  let .app function argument := term | fillDirectHead term
  let argument ← fillDirect argument
  let function ← spineDirect function
  pure <| term.updateApp! function argument

/-- The head of an application whose metavariable, if it is one, has no value. -/
partial def fillDirectHead (term : @& Expr) : Direct Expr :=
  if term.isMVar then return term else fillDirect term
end

/-! ## Lifting the values of a substitution

A value is put in below more binders than it was made under, at many places. All places at the same depth share one
lifted copy, and a copy that is lifted again is lifted from its origin: otherwise chains of values copy the copies. -/

structure Lifts where
  known : Std.HashMap (Key × UInt32) Expr := {}
  /-- For a lifted value the value it came from, and by how much it was lifted. -/
  origins : Table (Expr × UInt32) := {}
  kept : Array Expr := #[]

partial def lift (term : @& Expr) (first amount : UInt32) : StateM Lifts Expr := do
  if first.toNat ≥ term.looseBVarRange then return term
  if let .bvar index := term then return .bvar (index + amount.toNat)
  let shared := isShared term
  if shared then
    if let some (origin, before) := (← get).origins.find? (keyOf term) then
      if first ≤ before then return ← lift origin 0 (before + amount)
  let key := (keyOf term first, amount)
  let remember := first == 0 || shared
  if remember then
    if let some lifted := (← get).known[key]? then return lifted
  let lifted ← match term with
    | .mdata _ body => pure <| term.updateMData! (← lift body first amount)
    | .proj _ _ body => pure <| term.updateProj! (← lift body first amount)
    | .app function argument =>
      pure <| term.updateApp! (← lift function first amount) (← lift argument first amount)
    | .lam _ type body _ =>
      pure <| term.updateLambdaE! (← lift type first amount) (← lift body (first + 1) amount)
    | .forallE _ type body _ =>
      pure <| term.updateForallE! (← lift type first amount) (← lift body (first + 1) amount)
    | .letE _ type value body _ =>
      pure <| term.updateLetE! (← lift type first amount) (← lift value first amount) (← lift body (first + 1) amount)
    | _ => pure term
  if remember then
    modify fun state => { state with kept := state.kept.push term, known := state.known.insert key lifted }
  if first == 0 then
    modify fun state => { state with
      kept := state.kept.push lifted, origins := state.origins.insert (keyOf lifted) (term, amount) }
  return lifted

/-! ## Results by scope

Each delayed metavariable that is entered opens a scope, whose variables its arguments replace. A result holds from the
innermost scope that it needs up to the one it was found in; further in, a variable may be replaced anew. -/

/-- The open scopes from the innermost outwards, by numbers of which no two were ever the same. -/
abbrev Opened := List Nat

structure ScopedResult where
  result : Expr
  /-- The scopes that were open around the place where this was found, and how many. -/
  opened : Opened
  level : Nat
  /-- The level of the innermost scope whose variables it needs. -/
  needed : Nat

structure Scopes where
  opened : Opened := [0]
  /-- The level of the innermost scope. -/
  level : Nat := 0
  last : Nat := 0
  /-- What was found for a part, the innermost first. -/
  known : Table (List ScopedResult) := {}

@[inline] def Scopes.enter (scopes : Scopes) : Scopes :=
  let last := scopes.last + 1
  { scopes with opened := last :: scopes.opened, level := scopes.level + 1, last }

@[inline] def Scopes.leave (scopes : Scopes) : Scopes :=
  { scopes with opened := scopes.opened.tail, level := scopes.level - 1 }

/-- The scopes that two results share, from `level` outwards, but not beyond the scope that is needed. -/
def sharedScopes : Opened → Opened → (level needed : Nat) → Option (Opened × Nat)
  | a@(number :: a'), number' :: b', level, needed =>
    if number == number' then some (a, level) else
    if level ≤ needed then none else sharedScopes a' b' (level - 1) needed
  | _, _, _, _ => none

/-- The results that still hold; each is kept for those of its scopes only that are still open. -/
def stillHolding (opened : Opened) (level : Nat) : List ScopedResult → List ScopedResult
  | [] => []
  | found :: rest =>
    let common := min found.level level
    let shared := if found.needed > level then none else
      sharedScopes (found.opened.drop (found.level - common)) (opened.drop (level - common)) common found.needed
    match shared with
    | some (opened, level) => { found with opened, level } :: rest
    | none => stillHolding opened level rest

def Scopes.find (scopes : Scopes) (key : Key) : Option ScopedResult × Scopes :=
  match scopes.known.find? key with
  | none => (none, scopes)
  | some results =>
    let results := stillHolding scopes.opened scopes.level results
    let found := results.head?.filter (·.level == scopes.level)
    (found, { scopes with known := scopes.known.insert key results })

/-- Keeps a result; gives the one that was there before, if it holds as widely. -/
def Scopes.remember (scopes : Scopes) (key : Key) (result : Expr) (needed : Nat) : Expr × Scopes :=
  let results := stillHolding scopes.opened scopes.level ((scopes.known.find? key).getD [])
  let result := match results with
    | found :: _ => if found.needed == needed then found.result else result
    | [] => result
  let results := { result, opened := scopes.opened, level := scopes.level, needed } ::
    results.dropWhile (·.level ≥ needed)
  (result, { scopes with known := scopes.known.insert key results })

/-! ## Second pass: what is assigned with delay -/

structure Replacement where
  value : Expr
  /-- How many binders there were around the place that the value comes from. -/
  depth : UInt32
  scope : Nat
  deriving Inhabited

structure DelayedState where
  context : MetavarContext
  replaced : Std.HashMap FVarId Replacement := {}
  depth : UInt32 := 0
  scopes : Scopes := {}
  lifts : Lifts := {}
  /-- The innermost scope that the term under way has needed. -/
  needed : Nat := 0
  done : Std.HashSet MVarId := {}
  kept : Array Expr := #[]
  /-- Whether nothing in a part stays unassigned; and of a pending metavariable. -/
  settledTerms : Table Bool := {}
  settled : Std.HashMap MVarId Bool := {}

abbrev Delayed := StateM DelayedState

mutual
partial def isSettled (id : MVarId) : Delayed Bool := do
  if let some known := (← get).settled[id]? then return known
  modify fun state => { state with settled := state.settled.insert id false }
  let some value := (← get).context.getExprAssignmentExp id | return false
  let answer ← isSettledTerm value
  modify fun state => { state with settled := state.settled.insert id answer }
  return answer

partial def isSettledTerm (term : @& Expr) : Delayed Bool := do
  if !term.hasExprMVar then return true
  let key := keyOf term
  let shared := isShared term
  if shared then
    if let some known := (← get).settledTerms.find? key then return known
  let answer ← match term with
    | .mvar _ => pure false
    | .app function argument =>
      match term.getAppFn with
      | .mvar id =>
        match (← get).context.getDelayedMVarAssignmentExp id with
        | none => pure false
        | some delayed =>
          if delayed.fvars.size > term.getAppNumArgs then pure false else
          isSettled delayed.mvarIdPending <&&> areSettled term
      | _ => isSettledTerm function <&&> isSettledTerm argument
    | .lam _ type body _ | .forallE _ type body _ => isSettledTerm type <&&> isSettledTerm body
    | .letE _ type value body _ => isSettledTerm type <&&> isSettledTerm value <&&> isSettledTerm body
    | .mdata _ body | .proj _ _ body => isSettledTerm body
    | _ => pure true
  if shared then modify fun state => { state with settledTerms := state.settledTerms.insert key answer }
  return answer

/-- The arguments of an application. -/
partial def areSettled (term : @& Expr) : Delayed Bool := do
  let .app function argument := term | return true
  isSettledTerm argument <&&> areSettled function
end

/-- Outside of any settled metavariable no variable is replaced, and what is found may be written back. -/
@[inline] def isOutside : Delayed Bool := return (← get).replaced.isEmpty

def replacementOf (id : FVarId) : Delayed (Option Expr) := do
  let state ← get
  let some replacement := state.replaced[id]? | return none
  let more := state.depth - replacement.depth
  modify fun state => { state with needed := max state.needed replacement.scope }
  if more == 0 then return replacement.value
  modifyGet fun state =>
    let lifts := state.lifts
    let state := { state with lifts := {} }
    let (value, lifts) := (lift replacement.value 0 more).run lifts
    (some value, { state with lifts })

mutual
partial def fillDelayed (term : @& Expr) : Delayed Expr := do
  if !term.hasExprMVar && (!term.hasFVar || (← isOutside)) then return term
  match term with
  | .fvar id => return (← replacementOf id).getD term
  | .mvar _ => return term
  | _ =>
  let key := keyOf term (← get).depth
  let shared := isShared term
  if shared then
    let found ← modifyGet fun state =>
      let scopes := state.scopes
      let state := { state with scopes := {} }
      let (found, scopes) := scopes.find key
      (found, { state with scopes })
    if let some found := found then
      modify fun state => { state with needed := max state.needed found.needed }
      return found.result
  let before ← modifyGet fun state => (state.needed, { state with needed := 0 })
  let filled ← match term with
    | .mdata _ body => pure <| term.updateMData! (← fillDelayed body)
    | .proj _ _ body => pure <| term.updateProj! (← fillDelayed body)
    | .app .. => applicationDelayed term
    | .lam _ type body _ => pure <| term.updateLambdaE! (← fillDelayed type) (← fillBelow body)
    | .forallE _ type body _ => pure <| term.updateForallE! (← fillDelayed type) (← fillBelow body)
    | .letE _ type value body _ =>
      pure <| term.updateLetE! (← fillDelayed type) (← fillDelayed value) (← fillBelow body)
    | _ => pure term
  modifyGet fun state =>
    let (scopes, needed) := (state.scopes, state.needed)
    let state := { state with scopes := {}, needed := max before needed }
    let (filled, scopes) := if shared then scopes.remember key filled needed else (filled, scopes)
    (filled, { state with scopes })

partial def fillBelow (body : @& Expr) : Delayed Expr := do
  modify fun state => { state with depth := state.depth + 1 }
  let filled ← fillDelayed body
  modify fun state => { state with depth := state.depth - 1 }
  return filled

partial def applicationDelayed (term : @& Expr) : Delayed Expr := do
  if let .mvar id := term.getAppFn then
    if let some delayed := (← get).context.getDelayedMVarAssignmentExp id then
      if delayed.fvars.size ≤ term.getAppNumArgs then
        if ← isSettled delayed.mvarIdPending then return ← enter delayed term
        writeBack delayed.mvarIdPending
  spineDelayed term

partial def argumentsDelayed (term : @& Expr) (reversed : Array Expr) : Delayed (Array Expr) := do
  let .app function argument := term | return reversed
  argumentsDelayed function (reversed.push (← fillDelayed argument))

partial def spineDelayed (term : @& Expr) : Delayed Expr := do
  let .app function argument := term | fillDelayed term
  let argument ← fillDelayed argument
  let function ← spineDelayed function
  pure <| term.updateApp! function argument

/-- The value of a pending metavariable that is not settled, with what is settled in it filled in. -/
partial def writeBack (id : MVarId) : Delayed Unit := do
  let some value := (← get).context.getExprAssignmentExp id | return
  if (← get).done.contains id then return
  modify fun state => { state with done := state.done.insert id }
  let filled ← fillDelayed value
  unless samePlace value filled do
    modify fun state =>
      { state with kept := state.kept.push value, context := assignExp state.context id filled }

/-- The value of a settled delayed metavariable with its arguments. -/
partial def enter (delayed : DelayedMetavarAssignment) (term : @& Expr) : Delayed Expr := do
  let some value := (← get).context.getExprAssignmentExp delayed.mvarIdPending | return term
  let reversed ← argumentsDelayed term #[]
  let variables := delayed.fvars.map (·.fvarId!)
  let replaced := (← get).replaced
  let before := variables.map (replaced[·]?)
  modify fun state =>
    let scopes := state.scopes.enter
    let replaced := variables.size.fold (init := state.replaced) fun index _ replaced =>
      let value := reversed[reversed.size - 1 - index]!
      replaced.insert variables[index]! { value, depth := state.depth, scope := scopes.level }
    { state with scopes, replaced }
  let filled ← fillDelayed value
  modify fun state =>
    let scopes := state.scopes.leave
    let replaced := variables.size.fold (init := state.replaced) fun index _ replaced =>
      match before[index]! with
      | some replacement => replaced.insert variables[index]! replacement
      | none => replaced.erase variables[index]!
    { state with scopes, replaced, needed := min state.needed scopes.level }
  return applyBeta filled (reversed.size - variables.size) reversed
end

/-! ## What Lean calls -/

@[export lean_instantiate_level_mvars]
def fillLevelIn (context : MetavarContext) (level : Level) : MetavarContext × Level :=
  let (level, state) := (fillLevel level).run { context }
  (state.context, level)

@[export lean_instantiate_expr_mvars]
def fillTermIn (context : MetavarContext) (term : Expr) : BaseIO (MetavarContext × Expr) := uncounted fun _ =>
  return filledIn context term
where filledIn (context : MetavarContext) (term : Expr) : MetavarContext × Expr :=
  let (first, direct) := (fillDirect term).run { levels := { context } }
  if !direct.hasDelayed then (direct.levels.context, first) else
  let (second, delayed) := (fillDelayed first).run { context := direct.levels.context }
  (delayed.context, second)

end Runtime.Terms
