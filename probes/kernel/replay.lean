import Kernel.Environment
import Kernel.CasesOn
import Lean

/-!
replay <n> <Module>...: every declaration of these modules is given to Lean's kernel and to wean's, first as it stands, then,
for every n-th, with faults in it; what they make of it and how they refuse it is compared. Runs natively.
-/

open Lean

/-- A refusal as text; the numbers of the kernel's own locals mean nothing. -/
def said (why : Kernel.Exception) : IO String := do
  let text ← (why.toMessageData {}).toString
  let parts := text.splitOn "_kernel_fresh."
  return String.join (parts.take 1 ++ (parts.drop 1).map fun part => "_fresh" ++ (part.dropWhile Char.isDigit).toString)

/-- All of a constant, names and manners of binders too. -/
def shown (information : ConstantInfo) : String × List Expr :=
  let facts := match information with
    | .inductInfo v => s!"inductive {v.numParams} {v.numIndices} {v.all} {v.ctors} {v.numNested} {v.isRec} {v.isUnsafe} {v.isReflexive}"
    | .ctorInfo v => s!"constructor {v.induct} {v.cidx} {v.numParams} {v.numFields} {v.isUnsafe}"
    | .recInfo v => s!"recursor {v.all} {v.numParams} {v.numIndices} {v.numMotives} {v.numMinors} {v.k} {v.isUnsafe} {v.rules.map fun (r : RecursorRule) => (r.ctor, r.nfields)}"
    | .quotInfo v => s!"quotient {match v.kind with | .type => 0 | .ctor => 1 | .lift => 2 | .ind => 3}"
    | _ => "stated"
  let rules := match information with
    | .recInfo v => v.rules.map (·.rhs)
    | _ => []
  (s!"{information.name} {information.levelParams} {facts}", information.type :: rules)

def alike (left right : ConstantInfo) : Bool :=
  let ((facts, terms), (facts', terms')) := (shown left, shown right)
  facts == facts' && terms.length == terms'.length && (terms.zip terms').all fun (a, b) => a.equal b

/-- Where two terms part. -/
partial def parting (left right : Expr) : Option String :=
  if left.equal right then none else match left, right with
  | .app f a, .app g b => parting f g <|> parting a b
  | .lam n d b m, .lam n' d' b' m' | .forallE n d b m, .forallE n' d' b' m' =>
    if n != n' || m != m' then some s!"binder {repr n} {repr m} / {repr n'} {repr m'}" else parting d d' <|> parting b b'
  | .letE n t v b x, .letE n' t' v' b' x' =>
    if n != n' || x != x' then some s!"let {repr n} {x} / {repr n'} {x'}" else parting t t' <|> parting v v' <|> parting b b'
  | .proj _ _ e, .proj _ _ e' => parting e e'
  | left, right => some s!"{(repr left).pretty.take 300} / {(repr right).pretty.take 300}"

structure Progress where
  rate : Nat
  env : Kernel.Environment
  done : NameSet := {}
  counts : Std.HashMap String Nat := {}
  mine : Nat := 0
  theirs : Nat := 0

abbrev Replay := ReaderT Environment (StateRefT Progress IO)

def count (what : String) : Replay Unit := modify fun s => { s with counts := s.counts.alter what fun n => some (n.getD 0 + 1) }

def namesOf : Declaration → List Name
  | .quotDecl => [``Quot, ``Quot.mk, ``Quot.lift, ``Quot.ind]
  | .inductDecl _ _ types _ =>
    let recursors := match types with
      | [] => []
      | first :: _ => (List.range 30).map fun i => first.name ++ Name.mkSimple s!"rec_{i + 1}"
    types.flatMap (fun type => [type.name, type.name ++ `rec] ++ type.ctors.map (·.name)) ++ recursors
  | .mutualDefnDecl all => all.map (·.name)
  | .axiomDecl v => [v.name] | .defnDecl v => [v.name] | .thmDecl v => [v.name] | .opaqueDecl v => [v.name]

def compare (declaration : Declaration) (kind : String) : Replay (Option Kernel.Environment) := do
  let env := (← get).env
  let name := (namesOf declaration).headD .anonymous
  let start ← IO.monoNanosNow
  let theirs ← IO.lazyPure fun _ => env.addDeclCore 0 0 declaration none
  let between ← IO.monoNanosNow
  let ours ← IO.lazyPure fun _ => unsafe Kernel.added env declaration
  let finish ← IO.monoNanosNow
  modify fun s => { s with theirs := s.theirs + (between - start), mine := s.mine + (finish - between) }
  match theirs, ours with
  | .ok theirs, .ok ours =>
    let wrong := (namesOf declaration).filter fun name => match theirs.find? name, ours.find? name with
      | some a, some b => !alike a b
      | none, none => false
      | _, _ => true
    if wrong.isEmpty then count s!"{kind}: both accept" else
      count s!"{kind}: DIFFERENT CONSTANTS"
      IO.println s!"{kind} {name}: different {wrong}"
      if let some wrong := wrong.head? then
        let (some theirs, some ours) := ((theirs.find? wrong).map shown, (ours.find? wrong).map shown) | IO.println "  only one has it"
        IO.println s!"  Lean {theirs.1}\n  wean {ours.1}\n  {(theirs.2.zip ours.2).filterMap fun (a, b) => parting a b}"
    return some theirs
  | .error theirs, .error ours =>
    let (theirs, ours) := (← said theirs, ← said ours)
    if theirs == ours then count s!"{kind}: both refuse, same words" else
      count s!"{kind}: both refuse, other words"
      IO.println s!"{kind} {name}: other words\n  Lean {theirs}\n  wean {ours}"
    return none
  | .ok theirs, .error ours =>
    count s!"{kind}: ONLY LEAN ACCEPTS"
    IO.println s!"{kind} {name}: only Lean accepts; wean: {← said ours}"
    return some theirs
  | .error theirs, .ok _ =>
    count s!"{kind}: ONLY WEAN ACCEPTS"
    IO.println s!"{kind} {name}: only wean accepts; Lean: {← said theirs}"
    return none

/-- The `casesOn` of an inductive type, made by both. -/
def compareCases (env : Kernel.Environment) (name : Name) : Replay Unit := do
  match Lean.mkCasesOnImp env name, Kernel.CasesOn.make env name with
  | .ok (.defnDecl theirs), .ok (.defnDecl ours) =>
    let same := theirs.type.equal ours.type && theirs.value.equal ours.value && theirs.name == ours.name &&
      theirs.levelParams == ours.levelParams && theirs.safety == ours.safety && theirs.hints == ours.hints
    count (if same then "casesOn alike" else "casesOn DIFFERENT")
    unless same do IO.println s!"casesOn {name}: different {parting theirs.type ours.type} {parting theirs.value ours.value}"
  | .error _, .error _ => count "casesOn refused by both"
  | _, _ => count "casesOn DIFFERENT: made by one only"

/-- The first application below, its argument exchanged for the function. -/
partial def exchanged : Expr → Option Expr
  | .app f a => some (.app f f) <|> (exchanged a).map (.app f)
  | .lam n d b m => ((exchanged b).map (.lam n d · m)) <|> (exchanged d).map (.lam n · b m)
  | .forallE n d b m => ((exchanged b).map (.forallE n d · m)) <|> (exchanged d).map (.forallE n · b m)
  | .letE n t v b x => ((exchanged v).map (.letE n t · b x)) <|> (exchanged b).map (.letE n t v · x)
  | .mdata d e => (exchanged e).map (.mdata d)
  | .proj s i e => (exchanged e).map (.proj s i)
  | _ => none

/-- A definition with its value given to nothing, projected, bound by `let` and so on. -/
def faulty (type value : Expr) (parameters : List Name) : List (String × Expr × Expr × List Name) :=
  let nat := .const ``Nat []
  [("type as value", type, type, parameters),
   ("value as type", value, value, parameters),
   ("applied to itself", type, .app value value, parameters),
   ("literal as function", type, .app (.lit (.natVal 3)) value, parameters),
   ("let of another type", type, .letE `x nat value value false, parameters),
   ("projection", type, .proj ``Prod 1 value, parameters),
   ("metavariable", type, .app value (.mvar ⟨`m⟩), parameters),
   ("free variable", .fvar ⟨`f⟩, value, parameters),
   ("loose variable", type, .bvar 0, parameters),
   ("unknown constant", type, .const `no.such.thing [], parameters),
   ("binder of no type", type, .lam `x (.lit (.natVal 3)) (.bvar 0) .default, parameters),
   ("too many levels", type, .const ``Nat [.zero], parameters),
   ("parameter twice", type, value, `u :: `u :: parameters),
   ("parameter missing", type, value, parameters.drop 1)] ++
  ((exchanged value).map fun value => ("argument exchanged", type, value, parameters)).toList ++
  ((exchanged type).map fun type => ("argument of the type exchanged", type, value, parameters)).toList

def faults : Declaration → List (String × Declaration)
  | .defnDecl v => (faulty v.type v.value v.levelParams).map fun (kind, type, value, levelParams) =>
    (kind, .defnDecl { v with type, value, levelParams })
  | .thmDecl v => (faulty v.type v.value v.levelParams).map fun (kind, type, value, levelParams) =>
    (s!"theorem, {kind}", .thmDecl { v with type, value, levelParams })
  | .inductDecl parameters count types isUnsafe =>
    let change (kind : String) (f : InductiveType → InductiveType) := (s!"inductive, {kind}", Declaration.inductDecl parameters count (types.map f) isUnsafe)
    let changeType (kind : String) (f : Expr → Expr) := change kind fun t => { t with ctors := t.ctors.map fun c => { c with type := f c.type } }
    [(s!"inductive, more parameters", .inductDecl parameters (count + 1) types isUnsafe),
     (s!"inductive, fewer parameters", .inductDecl parameters (count - 1) types isUnsafe),
     (s!"inductive, level missing", .inductDecl (parameters.drop 1) count types isUnsafe),
     change "type is a value" fun t => { t with type := .const ``Nat.zero [] },
     change "constructor twice" fun t => { t with ctors := t.ctors ++ t.ctors },
     change "in Prop" fun t => { t with type := inProp t.type },
     changeType "constructor of Nat" fun _ => .const ``Nat [],
     changeType "negative" fun c => match types with
       | t :: _ => .forallE `f (.forallE `x (.const t.name (parameters.map .param)) (.const ``Nat []) .default) c .default
       | [] => c] ++
    (types.flatMap (·.ctors)).filterMap fun c => (exchanged c.type).map fun type =>
      changeType "argument exchanged" fun old => if old == c.type then type else old
  | _ => []
where
  inProp : Expr → Expr
    | .forallE n d b m => .forallE n d (inProp b) m
    | _ => .sort .zero

mutual
partial def replay (name : Name) : Replay Unit := do
  let whole ← read
  if (← get).done.contains name || ((← get).env.find? name).isSome then return
  modify fun s => { s with done := s.done.insert name }
  let some information := whole.find? name | throw <| .userError s!"no {name}"
  let grouped (all : List Name) : List ConstantInfo := all.filterMap whole.find?
  let together ← match information with
    | .inductInfo v => pure (grouped (v.all.flatMap fun n => n :: match whole.find? n with
      | some (.inductInfo v) => v.ctors
      | _ => []))
    | .ctorInfo v => replay v.induct; return
    | .recInfo v => v.all.forM replay; return
    | .defnInfo v => pure (if v.safety == .safe then [information] else grouped v.all)
    | .quotInfo _ => replay ``Eq; pure []
    | _ => pure [information]
  for one in together do modify fun s => { s with done := s.done.insert one.name }
  for one in together do one.getUsedConstantsAsSet.toList.forM replay
  let declaration := match information with
    | .axiomInfo v => .axiomDecl v
    | .thmInfo v => .thmDecl v
    | .opaqueInfo v => .opaqueDecl v
    | .defnInfo v =>
      let all := together.filterMap fun | .defnInfo v => some v | _ => none
      if v.safety == .safe then .defnDecl v else .mutualDefnDecl all
    | .inductInfo v => .inductDecl v.levelParams v.numParams (v.all.filterMap fun n => match whole.find? n with
        | some (.inductInfo v) => some { name := n, type := v.type, ctors := v.ctors.filterMap fun c => (whole.find? c).map fun i => { name := c, type := i.type } }
        | _ => none) v.isUnsafe
    | _ => .quotDecl
  let { done, rate, .. } ← get
  if done.size % rate == 0 then for (kind, declaration) in faults declaration do discard <| compare declaration kind
  if let some env ← compare declaration "as it stands" then
    modify fun s => { s with env }
    if let .inductDecl _ _ types _ := declaration then types.forM fun type => compareCases env type.name
    discard <| compare declaration "a second time"
end

unsafe def main (arguments : List String) : IO Unit := do
  let rate :: modules := arguments | throw <| .userError "replay <n> <Module>..."
  initSearchPath (← findSysroot)
  for module in modules do
    let whole ← importModules #[{ module := module.toName }] {} (loadExts := false)
    let some index := whole.getModuleIdx? module.toName | throw <| .userError module
    let data := whole.header.moduleData[index.toNat]!
    let start := (← importModules (data.imports.map fun i => { i with importAll := true }) {} (loadExts := false)).toKernelEnv
    let ((), progress) ← ((data.constNames.forM replay).run whole).run { env := start, rate := rate.toNat! }
    IO.println s!"{module}: {progress.done.size} constants; Lean {progress.theirs / 1000000} ms, wean {progress.mine / 1000000} ms"
    for (what, count) in progress.counts.toList.mergeSort (·.1 ≤ ·.1) do IO.println s!"{count}\t{what}"
