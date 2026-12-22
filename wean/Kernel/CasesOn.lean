import Lean.Environment

/-!
A type's `casesOn` made from its recursor (lean/src/library/constructions/cases_on.cpp): one motive, one case for each
constructor and no induction hypotheses. The motives of the other types of its block become the unit type.
-/

namespace Kernel.CasesOn
open Lean

/-- The binders of the recursor and of its cases, opened. -/
structure Opened where
  context : LocalContext := {}
  count : Nat := 0

abbrev M := StateT Opened (Except Lean.Kernel.Exception)

def openedAs (name : Name) (type : Expr) (manner : BinderInfo) : M Expr := do
  let id := ⟨.num `_cases_on_fresh (← get).count⟩
  modify fun { context, count } => { context := context.mkLocalDecl id name type manner, count := count + 1 }
  return .fvar id

/-- What a function type gives, its binders opened. -/
def openAll (type : Expr) (opened : Array Expr := #[]) : M (Array Expr × Expr) := do
  let mut (type, opened) := (type, opened)
  repeat
    let .forallE name domain body manner := type | break
    let argument ← openedAs name domain manner
    opened := opened.push argument
    type := body.instantiate1 argument
  return (opened, type)

/-- A function type with the unit type for what it gives, by `make` as a function or as a function type. -/
def withUnit (make : Name → Expr → Expr → BinderInfo → Expr) (unit : Expr) : Expr → Expr
  | .forallE name domain body _ => make name domain (withUnit make unit body) .default
  | _ => unit

def result : Expr → Expr
  | .forallE _ _ body _ => result body
  | type => type

def found (env : Lean.Kernel.Environment) (name : Name) : M ConstantInfo := do
  let some information := env.find? name | throw (.unknownConstant env name)
  return information

/-- The recursor's binders by what they are, and what is the same for all cases. -/
structure Setting where
  motives : Array Expr
  /-- The motive of the type itself. -/
  motive : Expr
  unit : Expr
  star : Expr

/-- What the recursor gets for one of its minor premises; for the type's own constructors (`isOwn`) with the case that
`casesOn` takes instead. -/
def caseFor (setting : Setting) (minor : Expr) (isOwn : Bool) : M (Expr × Option Expr) := do
  let some stated := (← get).context.find? minor.fvarId! | throw (.other "a minor premise expected")
  let mut type := stated.type
  let mut taken := #[]
  let mut fields := #[]
  repeat
    let .forallE name domain body manner := type | break
    let argument ← openedAs name domain manner
    let head := (result domain).getAppFn
    if setting.motives.contains head then
      let isMain := head == setting.motive
      taken := taken.push (← if isMain then pure argument else openedAs name (withUnit .forallE setting.unit domain) manner)
    else
      taken := taken.push argument
      fields := fields.push argument
    type := body.instantiate1 argument
  let { context, .. } ← get
  if !isOwn then return (context.mkLambda taken setting.star, none)
  let case ← openedAs stated.userName (context.mkForall fields type) stated.binderInfo
  return ((← get).context.mkLambda taken (mkAppN case fields), some case)

def make (env : Lean.Kernel.Environment) (name : Name) : Except Lean.Kernel.Exception Declaration := go.run' {} where
  go : M Declaration := do
    let .inductInfo family ← found env name
      | throw (.other s!"error in 'casesOn' generation, '{name}' is not an inductive datatype")
    let .recInfo recursor ← found env (mkRecName name) | throw (.other s!"{mkRecName name} is no recursor")
    let (binders, given) ← openAll recursor.type
    let parameters := binders.extract 0 recursor.numParams
    let motives := binders.extract recursor.numParams recursor.getFirstMinorIdx
    let minors := binders.extract recursor.getFirstMinorIdx recursor.getFirstIndexIdx
    let subject := binders.extract recursor.getFirstIndexIdx (recursor.getMajorIdx + 1)
    let levels := recursor.levelParams.map Level.param
    let sort := if recursor.levelParams.length == family.levelParams.length then .zero else levels.head!
    let some place := recursor.all.idxOf? name | throw (.other s!"{name} is not of its own block")
    let unit : Expr := .const ``PUnit [sort]
    let setting : Setting := { motives, motive := motives[place]!, unit, star := .const ``PUnit.unit [sort] }
    let owners ← recursor.all.flatMapM fun owner => do
      let .inductInfo { ctors, .. } ← found env owner | throw (.other s!"{owner} is no inductive type")
      return ctors.map fun _ => owner
    let mut arguments := parameters
    for motive in motives do
      let some stated := (← get).context.find? motive.fvarId! | throw (.other "a motive expected")
      arguments := arguments.push (if motive == setting.motive then motive else withUnit .lam unit stated.type)
    let mut cases := #[]
    for minor in minors, place in [0:minors.size] do
      let (argument, case?) ← caseFor setting minor (owners[place]? == some name)
      arguments := arguments.push argument
      cases := cases ++ case?.toArray
    let { context, .. } ← get
    let taken := parameters ++ #[setting.motive] ++ subject ++ cases
    let type := context.mkForall taken given
    let value := context.mkLambda taken (mkAppN (.const recursor.name levels) (arguments ++ subject))
    let isUnsafe (term : Expr) := (term.find? fun part =>
      part.isConst && (env.find? part.constName!).any (·.isUnsafe)).isSome
    let safety := if isUnsafe type || isUnsafe value then .unsafe else .safe
    return .defnDecl { name := .str name "casesOn", levelParams := recursor.levelParams, type, value, hints := .abbrev, safety }

end Kernel.CasesOn
