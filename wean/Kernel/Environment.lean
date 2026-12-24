import wean.Kernel.Nested
import Lean.Environment
import Lean.Util.PtrSet

/-!
The kernel as Lean's elaborator asks it (lean/src/kernel/environment.cpp, library/elab_environment.cpp): declarations
added to an environment, terms compared, reduced and typed. Lean's terms are read into the kernel's own, constants when
the kernel first asks for them; what it makes or complains of is written as Lean's terms again.
-/

namespace Kernel
open Lean (Name Expr FVarId LocalContext ConstantInfo BinderInfo PtrMap mkPtrMap)

/-! ### Lean's terms read -/

/-- `terms`: by the place of the expression, so that a shared part is read once. `locals`: Lean's free variables and its
metavariables by the place of the kernel's local; `places`: the other way round, for one variable may come as many
expressions. -/
unsafe structure Reading where
  terms : PtrMap Expr Term := mkPtrMap
  locals : Array Expr := #[]
  places : Std.HashMap Expr Nat := {}

unsafe abbrev ReadingM := ReaderT LocalContext (StateT Reading KernelM)

/-- A level's metavariable is a parameter whose name ends so. -/
def levelHole := "_hole"

def levelOf : Lean.Level → KernelM Level
  | .zero => return .zero
  | .succ level => return .successor (← levelOf level)
  | .max left right => return .max (← levelOf left) (← levelOf right)
  | .imax left right => return .imax (← levelOf left) (← levelOf right)
  | .param name => return .parameter name
  | .mvar id => return .parameter (.str id.name levelHole)

def mannerOf : BinderInfo → Manner
  | .default => .explicit
  | .implicit => .implicit
  | .strictImplicit => .strictImplicit
  | .instImplicit => .byInstance

mutual

unsafe def termOf (expression : @& Expr) : ReadingM Term := do
  -- what no other expression holds is not met again, and a variable is quicker made again than remembered
  let isRemembered := !(expression.isBVar || isExclusiveUnsafe expression)
  if isRemembered then
    if let some known := (← get).terms.find? expression then return known
  let made ← match expression with
    | .bvar index => make (.bound index)
    | .fvar id => localFor expression do
      let some found := (← read).find? id | newUntyped id.name "unknown free variable"
      let type ← termOf found.type
      let value ← found.value?.mapM termOf
      newLocal type { name := found.userName, manner := mannerOf found.binderInfo } value
    | .mvar id => localFor expression do newUntyped id.name "kernel type checker does not support meta variables"
    | .sort level => make (.sort (← levelOf level))
    | .const name levels => make (.constant name (← levels.mapM (levelOf ·)))
    | .app function argument => apply (← termOf function) (← termOf argument)
    | .lam name domain body manner => binder .lambda name domain body manner
    | .forallE name domain body manner => binder .pi name domain body manner
    | .letE name type value body isHave =>
      make (.letIn { name, manner := if isHave then .opaquely else .explicit }
        (← termOf type) (← termOf value) (← termOf body))
    | .lit (.natVal value) => natural value
    | .lit (.strVal value) => make (.text value)
    | .mdata said inner => make (.marked { said } (← termOf inner))
    | .proj family field value => make (.projection family field (← termOf value))
  if isRemembered then modify fun reading => { reading with terms := reading.terms.insert expression made }
  return made
where
  binder (kind : Binder) (name : Name) (domain body : Expr) (manner : BinderInfo) : ReadingM Term := do
    make (.binder kind { name, manner := mannerOf manner } (← termOf domain) (← termOf body))

/-- The local of a variable, made when it is first met. -/
unsafe def localFor (variable_ : Expr) (new : ReadingM Term) : ReadingM Term := do
  if let some place := (← get).places[variable_]? then return ← make (.free place)
  let made ← new
  modify fun reading => { reading with
    locals := reading.locals.push variable_
    places := reading.places.insert variable_ reading.locals.size }
  return made

end

/-- A term without free variables. -/
unsafe def closedTermOf (expression : Expr) : KernelM Term := do ((termOf expression).run {}).run' {}

/-- What a definition, a theorem or an opaque constant stands for. -/
def valueGiven? (information : ConstantInfo) : Option Expr := information.value? (allowOpaque := true)

/-- `hasValue`: whether it is given with its value. -/
unsafe def constantOf (information : ConstantInfo) (hasValue := true) : KernelM Constant := do
  let type ← closedTermOf information.type
  let value ← if hasValue then (valueGiven? information).mapM closedTermOf else pure none
  let (form, safety) ← match information with
    | .axiomInfo facts => pure (.assumption, .of facts.isUnsafe)
    | .defnInfo facts =>
      let hint := match facts.hints with
        | .opaque => .last
        | .abbrev => .first
        | .regular height => .height height.toNat
      let safety := match facts.safety with
        | .safe => .safe
        | .partial => .partial_
        | .unsafe => .unsafe_
      pure (.definition value hint, safety)
    | .thmInfo _ => pure (.proof value, .safe)
    | .opaqueInfo facts => pure (.sealed value, .of facts.isUnsafe)
    | .quotInfo _ => pure (.quotient, .safe)
    | .inductInfo facts =>
      pure (.family { parameters := facts.numParams, indices := facts.numIndices, constructors := facts.ctors,
                      recursive := facts.isRec, reflexive := facts.isReflexive, nested := facts.numNested,
                      all := facts.all }, .of facts.isUnsafe)
    | .ctorInfo facts =>
      pure (.constructor { family := facts.induct, place := facts.cidx, parameters := facts.numParams,
                           fields := facts.numFields }, .of facts.isUnsafe)
    | .recInfo facts =>
      let rules ← facts.rules.mapM fun rule =>
        return { constructor := rule.ctor, fields := rule.nfields, value := ← closedTermOf rule.rhs }
      let recursor := { family := .anonymous, parameters := facts.numParams, indices := facts.numIndices,
                        motives := facts.numMotives, minors := facts.numMinors, rules, byTypeAlone := facts.k,
                        all := facts.all : Recursor }
      pure (← recursor.ofType type, .of facts.isUnsafe)
  return { name := information.name, parameters := information.levelParams, type, form, safety }

/-! ### The kernel's terms written -/

/-- `expressions`: by the term's dress. `known`: which of Lean's variables the first locals are; the others are
added to the context, in their order, when a term names them. -/
structure Writing where
  known : Array Expr := #[]
  context : LocalContext := {}
  expressions : Std.HashMap UInt64 Expr := {}

abbrev WritingM := StateT Writing KernelM

def freshPrefix := `_kernel_fresh

def writtenLevel : Level → Lean.Level
  | .zero => .zero
  | .successor level => .succ (writtenLevel level)
  | .max left right => .max (writtenLevel left) (writtenLevel right)
  | .imax left right => .imax (writtenLevel left) (writtenLevel right)
  | .parameter name => match name with
    | .str id mark => if mark == levelHole then .mvar ⟨id⟩ else .param name
    | _ => .param name

def writtenManner : Manner → BinderInfo
  | .explicit | .opaquely => .default
  | .implicit => .implicit
  | .strictImplicit => .strictImplicit
  | .byInstance => .instImplicit

/-- The places of the locals a term holds, and of those their types and values hold. -/
partial def placesIn (term : Term) (found : Std.TreeSet Nat) : StateT (Std.HashSet UInt64) KernelM (Std.TreeSet Nat) := do
  if !term.holdsFree || (← get).contains term.number then return found
  modify (·.insert term.number)
  if let .free place := term.form then
    let { type, value, .. } ← localOf term
    let found ← placesIn type (found.insert place)
    return ← (value.map (placesIn · found)).getD (return found)
  let parts := term.form.fold #[] fun parts part _ => parts.push part
  parts.foldlM (fun found part => placesIn part found) found

partial def written (term : Term) : WritingM Expr := do
  if let some known := (← get).expressions[term.dress]? then return known
  let made ← match term.form with
    | .bound index => pure (.bvar index)
    | .free place => writtenLocal place term
    | .sort level => pure (.sort (writtenLevel level))
    | .constant name levels => pure (.const name (levels.map writtenLevel))
    | .natural value => pure (.lit (.natVal value))
    | .text value => pure (.lit (.strVal value))
    | .apply function argument => return .app (← written function) (← written argument)
    | .binder kind label domain body =>
      let make := match kind with
        | .lambda => Expr.lam
        | .pi => Expr.forallE
      return make label.name (← written domain) (← written body) (writtenManner label.manner)
    | .letIn label type value body =>
      pure (.letE label.name (← written type) (← written value) (← written body) (label.manner == .opaquely))
    | .projection family field value => pure (.proj family field (← written value))
    | .marked mark inner => return .mdata mark.said (← written inner)
  modify fun writing => { writing with expressions := writing.expressions.insert term.dress made }
  return made
where
  writtenLocal (place : Nat) (term : Term) : WritingM Expr := do
    if let some known := (← get).known[place]? then return known
    let { type, value, label, .. } ← localOf term
    let id := ⟨.num freshPrefix place⟩
    let type ← written type
    let value ← value.mapM written
    modify fun writing => { writing with context := match value with
      | none => writing.context.mkLocalDecl id label.name type (writtenManner label.manner)
      | some value => writing.context.mkLetDecl id label.name type value }
    return .fvar id

/-- The locals these terms hold, and those the checker is inside, in the context, the outer ones first. -/
def writtenLocals (terms : List Term) : WritingM Unit := do
  let around ← (← getThe State).scope.mapM fun place => make (.free place)
  let places ← ((around ++ terms).foldlM (fun found term => placesIn term found) {}).run' {}
  for place in places do discard <| written (← make (.free place))

/-- What the kernel has made; a type that was `stated` is taken as it stood there. -/
def writtenConstant (constant : Constant) (stated : List (Name × Expr)) : WritingM ConstantInfo := do
  let { name, parameters := levelParams, form, safety, .. } := constant
  let type ← match stated.lookup name with
    | some type => pure type
    | none => written constant.type
  let isUnsafe := safety == .unsafe_
  match form with
  | .family facts =>
    return .inductInfo { name, levelParams, type, isUnsafe, numParams := facts.parameters, numIndices := facts.indices,
                         all := facts.all, ctors := facts.constructors, numNested := facts.nested,
                         isRec := facts.recursive, isReflexive := facts.reflexive }
  | .constructor facts =>
    return .ctorInfo { name, levelParams, type, isUnsafe, induct := facts.family, cidx := facts.place,
                       numParams := facts.parameters, numFields := facts.fields }
  | .recursor facts =>
    let rules ← facts.rules.mapM fun rule =>
      return { ctor := rule.constructor, nfields := rule.fields, rhs := ← written rule.value }
    return .recInfo { name, levelParams, type, isUnsafe, all := facts.all, numParams := facts.parameters,
                      numIndices := facts.indices, numMotives := facts.motives, numMinors := facts.minors, rules,
                      k := facts.byTypeAlone }
  | .quotient =>
    let kind := match name with
      | `Quot.mk => .ctor
      | `Quot.lift => .lift
      | `Quot.ind => .ind
      | _ => .type
    return .quotInfo { name, levelParams, type, kind }
  | .assumption | .definition .. | .proof _ | .sealed _ => refuse s!"{name} is not made by the kernel"

/-! ### Questions -/

section
open Lean.Kernel (Environment Exception)

@[extern "lean_environment_add"] opaque addInformation (env : Environment) (information : ConstantInfo) : Environment
@[extern "lean_environment_quot_init"] opaque hasQuotients (env : Environment) : Bool
@[extern "lean_environment_mark_quot_init"] opaque markQuotients (env : Environment) : Environment

/-- The limits of who asks: how many steps the check may take with those taken before it, and how deep it may go, zero for no
limit, and the token that says when to stop. `count` is told the steps that it took. -/
structure Limits where
  mostSteps : Nat := 0
  stepsBefore : Nat := 0
  count : Nat → BaseIO Unit := fun _ => return
  mostDepth : Nat := 0
  cancelled : Option IO.CancelToken := none

/-- The kernel calls itself more often than the elaborator does for the same term, so it may go that much deeper. -/
def depthFactor := 16

@[extern "lean_elab_environment_of_kernel_env"] opaque elaboratorOf (env : Environment) : Lean.Environment

/-- Runs the code of a constant of a type whose values are `α`. -/
unsafe def codeValue (α : Type) (env : Environment) (name : Name) : Except String α :=
  (elaboratorOf env).evalConst α {} name

unsafe def outsideOf (env : Environment) (limits : Limits) : Outside :=
  let outside : Outside := {
    constant? := fun name => (env.find? name).mapM fun information => (constantOf information (hasValue := false)).run {}
    value? := fun name => ((env.find? name).bind valueGiven?).mapM fun value => (closedTermOf value).run {}
    compiled := { truth := codeValue Bool env, number := codeValue Nat env }
    diagnoses := env.isDiagnosticsEnabled }
  { outside with
    isInterrupted := fun _ => limits.cancelled.any fun token => unsafeBaseIO token.isSet
    mostSteps := if limits.mostSteps == 0 then none else some (limits.mostSteps - limits.stepsBefore)
    deepest := if limits.mostDepth == 0 then outside.deepest else min outside.deepest (limits.mostDepth * depthFactor) }

/-- What is wrong, as Lean says it. -/
def writtenRefusal (env : Environment) (declaration : Lean.Declaration) (name : Name) (why : Refusal) :
    WritingM Exception := do
  writtenLocals why.terms
  match why with
  | .unknownConstant name => return .unknownConstant env name
  | .declaredAlready name => return .alreadyDeclared env name
  | .valueType given => return .declTypeMismatch env declaration (← written given)
  | .noFunction term => about (← written term) .funExpected
  | .noType term => about (← written term) .typeExpected
  | .letType name given expected =>
    let (given, expected) := (← written given, ← written expected)
    return .letTypeMismatch env (← get).context name given expected
  | .argumentType application function argument =>
    let (application, function, argument) := (← written application, ← written function, ← written argument)
    return .appTypeMismatch env (← get).context application function argument
  | .projection term => about (← written term) .invalidProj
  | .noProposition type => return .thmTypeIsNotProp env name (← written type)
  | .other why => return .other why
where
  about (term : Expr) (make : Environment → LocalContext → Expr → Exception) : WritingM Exception :=
    return make env (← get).context term

def writtenLimit : Limit → Exception
  | .depth => .deepRecursion
  | .steps => .deterministicTimeout
  | .interrupted => .interrupted
  | .other why => .other why

/-- The answer, once its steps are counted. Not inlined, else the count may be dropped. -/
@[noinline] unsafe def counted (limits : Limits) (steps : Nat) (answer : α) : α := unsafeBaseIO do
  limits.count steps
  return answer

/-- The answer to a question about terms, in which the free variables of the context may occur. -/
unsafe def answered (env : Environment) (question : List Term → KernelM α) (answer : α → WritingM β)
    (terms : List Expr := []) (context : LocalContext := {}) (declaration : Lean.Declaration := .quotDecl)
    (name : Name := .anonymous) (limits : Limits := {}) : Except Exception β :=
  let whole : KernelM (Except Exception β) := do
    let (terms, { locals, .. }) ← ((terms.mapM termOf).run context).run {}
    let writing := { known := locals, context }
    try .ok <$> (answer (← question terms)).run' writing
    catch
      | .refused why => .error <$> (writtenRefusal env declaration name why).run' writing
      | .gaveUp why => return .error (writtenLimit why)
  match whole.run (outsideOf env limits) { hasQuotients := hasQuotients env } with
  | .ok result { steps, .. } => counted limits steps result
  | .error stop { steps, .. } => counted limits steps <| .error <| match stop with
    | .refused why => .other (toString why)
    | .gaveUp why => writtenLimit why

unsafe def isDefEq (env : Environment) (context : LocalContext) (left right : Expr) (limits : Limits := {}) : Except Exception Bool :=
  let ask
    | [left, right] => isSame left right
    | _ => return false
  answered env ask pure [left, right] context (limits := limits)

/-- A question about one term. -/
unsafe def answeredFor (env : Environment) (context : LocalContext) (term : Expr) (limits : Limits)
    (question : Term → KernelM Term) : Except Exception Expr :=
  answered env (fun terms => question terms.head!) written [term] context (limits := limits)

unsafe def whnfOf (env : Environment) (context : LocalContext) (term : Expr) (limits : Limits := {}) : Except Exception Expr :=
  answeredFor env context term limits whnf

unsafe def typeOfTerm (env : Environment) (context : LocalContext) (term : Expr) (limits : Limits := {}) : Except Exception Expr :=
  answeredFor env context term limits (typeOf · true)

/-! ### Declarations -/

/-- What the declaration says itself, to be added as it stands. -/
def statedInformation : Lean.Declaration → List ConstantInfo
  | .axiomDecl facts => [.axiomInfo facts]
  | .defnDecl facts => [.defnInfo facts]
  | .thmDecl facts => [.thmInfo facts]
  | .opaqueDecl facts => [.opaqueInfo facts]
  | .mutualDefnDecl all => all.map .defnInfo
  | .quotDecl | .inductDecl .. => []

/-- Terms with holes are refused before anything else is asked of them, but for a name that is taken. -/
def refuseHoles (env : Environment) (parts : List (Name × Expr)) : Except Exception Unit :=
  parts.forM fun (name, term) => do
    if term.hasMVar then throw (.declHasMVars env name term)
    if term.hasFVar then throw (.declHasFVars env name term)

def partsOf (information : ConstantInfo) : List (Name × Expr) :=
  (information.name, information.type) :: ((valueGiven? information).map (information.name, ·)).toList

/-- An inductive declaration's own types by their names. -/
def statedTypes (types : List Lean.InductiveType) : List (Name × Expr) :=
  types.flatMap fun type => (type.name, type.type) :: type.ctors.map fun constructor => (constructor.name, constructor.type)

/-- All that the kernel has added in answer to a question. -/
def writtenAdditions (stated : List (Name × Expr)) (_ : Unit) : WritingM (List ConstantInfo) := do
  (← getThe State).constants.records.toList.mapM (writtenConstant · stated)

unsafe def inductiveOf (parameters : List Name) (count : Nat) (types : List Lean.InductiveType) (isUnsafe : Bool) :
    KernelM Declaration := do
  let types ← types.mapM fun type => do
    let constructors ← type.ctors.mapM fun constructor =>
      return { name := constructor.name, type := ← closedTermOf constructor.type : StatedConstructor }
    return { name := type.name, type := ← closedTermOf type.type, constructors : StatedType }
  return { levelParameters := parameters, count, types, safety := .of isUnsafe }

/-- The environment that also knows what was unfolded. -/
def withUnfoldings (env : Environment) (unfoldings : Array Name) : Environment :=
  env.setDiagnostics (unfoldings.foldl Lean.Kernel.Environment.Diagnostics.recordUnfold env.getDiagnostics)

/-- The environment with the declaration, `checked` or taken as it is; what an inductive type brings is always made. -/
unsafe def added (env : Environment) (declaration : Lean.Declaration) (checked := true) (limits : Limits := {}) :
    Except Exception Environment := do
  let ask (question : KernelM Unit) (stated : List (Name × Expr)) (name : Name := .anonymous) :=
    answered env (declaration := declaration) (name := name) (limits := limits) (fun _ => question) fun made =>
      return (← writtenAdditions stated made, (← getThe State).unfoldings)
  let withMade (made : List ConstantInfo × Array Name) := withUnfoldings (made.1.foldl addInformation env) made.2
  match declaration with
  | .quotDecl =>
    if hasQuotients env then return env
    return markQuotients (withMade (← ask declareQuotients []))
  | .inductDecl parameters count types isUnsafe =>
    let stated := statedTypes types
    refuseHoles env stated
    return withMade (← ask (do declareInductive (← inductiveOf parameters count types isUnsafe)) stated)
  | _ =>
    let stated := statedInformation declaration
    let mut env := env
    if checked then
      for information in stated do
        if (env.find? information.name).isSome then throw (.alreadyDeclared env information.name)
        refuseHoles env (partsOf information)
      let name := (stated.map (·.name)).headD .anonymous
      let question := do
        let constants ← stated.mapM (constantOf ·)
        match declaration, constants with
        | .mutualDefnDecl _, _ => declareTogether constants
        | _, _ => constants.forM declare
      let unfoldings ← answered env (declaration := declaration) (name := name) (limits := limits)
        (fun _ => question) fun _ => return (← getThe State).unfoldings
      env := withUnfoldings env unfoldings
    return stated.foldl addInformation env

end

end Kernel
