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
    if let some filled := (← get).known[key]? then return filled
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
    if let some filled := (← get).known[key]? then return filled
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
    if let some (origin, before) := (← get).origins[keyOf term]? then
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
  match scopes.known[key]? with
  | none => (none, scopes)
  | some results =>
    let results := stillHolding scopes.opened scopes.level results
    let found := results.head?.filter (·.level == scopes.level)
    (found, { scopes with known := scopes.known.insert key results })

/-- Keeps a result; gives the one that was there before, if it holds as widely. -/
def Scopes.remember (scopes : Scopes) (key : Key) (result : Expr) (needed : Nat) : Expr × Scopes :=
  let results := stillHolding scopes.opened scopes.level (scopes.known.getD key [])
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

/-- What the walk writes down, each in a cell of its own, as every part of the term changes one or two of them. -/
structure Delaying where
  context : IO.Ref MetavarContext
  replaced : IO.Ref (Std.HashMap FVarId Replacement)
  scopes : IO.Ref Scopes
  lifts : IO.Ref Lifts
  /-- The innermost scope that the term under way has needed. -/
  needed : IO.Ref Nat
  done : IO.Ref (Std.HashSet MVarId)
  kept : IO.Ref (Array Expr)
  /-- Whether nothing in a part stays unassigned; and of a pending metavariable. -/
  settledTerms : IO.Ref (Table Bool)
  settled : IO.Ref (Std.HashMap MVarId Bool)

def Delaying.new (context : MetavarContext) : BaseIO Delaying :=
  return {
    context := ← IO.mkRef context
    replaced := ← IO.mkRef {}
    scopes := ← IO.mkRef {}
    lifts := ← IO.mkRef {}
    needed := ← IO.mkRef 0
    done := ← IO.mkRef {}
    kept := ← IO.mkRef #[]
    settledTerms := ← IO.mkRef {}
    settled := ← IO.mkRef {} }

/-- Where the walk is: below how many binders, and whether outside of any settled metavariable, where no variable is
replaced and what is found may be written back. -/
structure Spot where
  depth : UInt32 := 0
  isOutside : Bool := true

@[inline] def Spot.below (spot : Spot) : Spot := { spot with depth := spot.depth + 1 }

namespace Delaying

def valueOf? (walk : @& Delaying) (id : MVarId) : BaseIO (Option Expr) :=
  return (← walk.context.get).getExprAssignmentExp id

@[inline] def need (walk : @& Delaying) (scope : Nat) : BaseIO Unit := do
  if (← walk.needed.get) < scope then walk.needed.set scope

mutual
partial def isSettled (walk : @& Delaying) (id : MVarId) : BaseIO Bool := do
  if let some known := (← walk.settled.get)[id]? then return known
  walk.settled.modify (·.insert id false)
  let some value ← walk.valueOf? id | return false
  let answer ← walk.isSettledTerm value
  walk.settled.modify (·.insert id answer)
  return answer

partial def isSettledTerm (walk : @& Delaying) (term : @& Expr) : BaseIO Bool := do
  if !term.hasExprMVar then return true
  let key := keyOf term
  let shared := isShared term
  if shared then
    if let some known := (← walk.settledTerms.get)[key]? then return known
  let answer ← match term with
    | .mvar _ => pure false
    | .app function argument =>
      match term.getAppFn with
      | .mvar id =>
        match (← walk.context.get).getDelayedMVarAssignmentExp id with
        | none => pure false
        | some delayed =>
          if delayed.fvars.size > term.getAppNumArgs then pure false else
          walk.isSettled delayed.mvarIdPending <&&> walk.areSettled term
      | _ => walk.isSettledTerm function <&&> walk.isSettledTerm argument
    | .lam _ type body _ | .forallE _ type body _ => walk.isSettledTerm type <&&> walk.isSettledTerm body
    | .letE _ type value body _ =>
      walk.isSettledTerm type <&&> walk.isSettledTerm value <&&> walk.isSettledTerm body
    | .mdata _ body | .proj _ _ body => walk.isSettledTerm body
    | _ => pure true
  if shared then walk.settledTerms.modify (·.insert key answer)
  return answer

/-- The arguments of an application. -/
partial def areSettled (walk : @& Delaying) (term : @& Expr) : BaseIO Bool := do
  let .app function argument := term | return true
  walk.isSettledTerm argument <&&> walk.areSettled function
end

def replacementOf (walk : @& Delaying) (id : FVarId) (depth : UInt32) : BaseIO (Option Expr) := do
  let some replacement := (← walk.replaced.get)[id]? | return none
  walk.need replacement.scope
  let more := depth - replacement.depth
  if more == 0 then return replacement.value
  walk.lifts.modifyGet fun lifts => ((lift replacement.value 0 more).run lifts).map some _root_.id

/-- Whether the walk leaves the term as it is. -/
@[inline] def stays (term : @& Expr) (spot : Spot) : Bool := !term.hasExprMVar && (spot.isOutside || !term.hasFVar)

mutual
partial def fill (walk : @& Delaying) (term : @& Expr) (spot : Spot) : BaseIO Expr := do
  if stays term spot then return term
  match term with
  | .fvar id => return (← walk.replacementOf id spot.depth).getD term
  | .mvar _ => return term
  | _ =>
  let shared := isShared term
  if shared then
    if let some found ← walk.scopes.modifyGet (·.find (keyOf term spot.depth)) then
      walk.need found.needed
      return found.result
  let before ← walk.needed.swap 0
  let filled ← match term with
    | .mdata _ body => pure <| term.updateMData! (← walk.fill body spot)
    | .proj _ _ body => pure <| term.updateProj! (← walk.fill body spot)
    | .app .. => walk.application term spot
    | .lam _ type body _ => pure <| term.updateLambdaE! (← walk.fill type spot) (← walk.fill body spot.below)
    | .forallE _ type body _ => pure <| term.updateForallE! (← walk.fill type spot) (← walk.fill body spot.below)
    | .letE _ type value body _ =>
      pure <| term.updateLetE! (← walk.fill type spot) (← walk.fill value spot) (← walk.fill body spot.below)
    | _ => pure term
  let filled ← if shared then
      let needed ← walk.needed.get
      walk.scopes.modifyGet (·.remember (keyOf term spot.depth) filled needed)
    else pure filled
  walk.need before
  return filled

partial def application (walk : @& Delaying) (term : @& Expr) (spot : Spot) : BaseIO Expr := do
  if let .mvar id := term.getAppFn then
    if let some delayed := (← walk.context.get).getDelayedMVarAssignmentExp id then
      if delayed.fvars.size ≤ term.getAppNumArgs then
        if ← walk.isSettled delayed.mvarIdPending then return ← walk.enter delayed term spot
        walk.writeBack delayed.mvarIdPending spot
  walk.spine term spot

partial def arguments (walk : @& Delaying) (term : @& Expr) (spot : Spot) (reversed : Array Expr) :
    BaseIO (Array Expr) := do
  let .app function argument := term | return reversed
  walk.arguments function spot (reversed.push (← walk.fill argument spot))

partial def spine (walk : @& Delaying) (term : @& Expr) (spot : Spot) : BaseIO Expr := do
  if stays term spot then return term
  let .app function argument := term | walk.fill term spot
  let argument ← walk.fill argument spot
  let function ← walk.spine function spot
  return term.updateApp! function argument

/-- The value of a pending metavariable that is not settled, with what is settled in it filled in. -/
partial def writeBack (walk : @& Delaying) (id : MVarId) (spot : Spot) : BaseIO Unit := do
  let some value ← walk.valueOf? id | return
  if (← walk.done.get).contains id then return
  walk.done.modify (·.insert id)
  let filled ← walk.fill value spot
  unless samePlace value filled do
    walk.kept.modify (·.push value)
    walk.context.modify (assignExp · id filled)

/-- The value of a settled delayed metavariable with its arguments. -/
partial def enter (walk : @& Delaying) (delayed : DelayedMetavarAssignment) (term : @& Expr) (spot : Spot) :
    BaseIO Expr := do
  let some value ← walk.valueOf? delayed.mvarIdPending | return term
  let reversed ← walk.arguments term spot #[]
  let variables := delayed.fvars.map (·.fvarId!)
  let before := variables.map ((← walk.replaced.get)[·]?)
  walk.scopes.modify (·.enter)
  let scope := (← walk.scopes.get).level
  walk.replaced.modify fun replaced => variables.size.fold (init := replaced) fun index _ replaced =>
    replaced.insert variables[index]! { value := reversed[reversed.size - 1 - index]!, depth := spot.depth, scope }
  let filled ← walk.fill value { spot with isOutside := spot.isOutside && variables.isEmpty }
  walk.scopes.modify (·.leave)
  walk.replaced.modify fun replaced => variables.size.fold (init := replaced) fun index _ replaced =>
    match before[index]! with
    | some replacement => replaced.insert variables[index]! replacement
    | none => replaced.erase variables[index]!
  if (← walk.needed.get) ≥ scope then walk.needed.set (scope - 1)
  return applyBeta filled (reversed.size - variables.size) reversed
end

end Delaying

/-! ## What Lean calls -/

@[export lean_instantiate_level_mvars]
def fillLevelIn (context : MetavarContext) (level : Level) : MetavarContext × Level :=
  let (level, state) := (fillLevel level).run { context }
  (state.context, level)

@[export lean_instantiate_expr_mvars]
def fillTermIn (context : MetavarContext) (term : Expr) : BaseIO (MetavarContext × Expr) := uncounted fun _ =>
  filledIn context term
where filledIn (context : MetavarContext) (term : Expr) : BaseIO (MetavarContext × Expr) := do
  let (first, direct) := (fillDirect term).run { levels := { context } }
  if !direct.hasDelayed then return (direct.levels.context, first)
  let walk ← Delaying.new direct.levels.context
  let second ← walk.fill first {}
  return (← walk.context.get, second)

end Runtime.Terms
