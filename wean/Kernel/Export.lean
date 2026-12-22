import Kernel.Nested
import Kernel.Json

/-!
Files of lean4export, line by line: each states one name, level or term by its number, or declares something
(data/lean4export/format_ndjson.md). A declaration is given to the kernel at once.
-/

namespace Kernel
open Lean (Name)

/-- What the file has numbered so far: in order in an array, any other by its number. -/
structure Numbering (α : Type) where
  what : String
  inOrder : Array α := #[]
  others : Map Nat α := {}

/-- A number stated again holds from there on. -/
def Numbering.add (numbering : Numbering α) (number : Nat) (made : α) : Numbering α :=
  let { what, inOrder, others } := numbering
  if number == inOrder.size then { what, others, inOrder := inOrder.push made }
  else if number < inOrder.size then { what, others, inOrder := inOrder.set! number made }
  else { what, inOrder, others := others.add (number, made) }

/-- Every file's first name and level are the same. `described`: whether its first line is read. -/
structure ExportFile where
  names : Numbering Name := { what := "name", inOrder := #[.anonymous] }
  levels : Numbering Level := { what := "level", inOrder := #[.zero] }
  terms : Numbering Term := { what := "term" }
  described : Bool := false

abbrev ReadM := StateT ExportFile KernelM

def Numbering.at (numbering : Numbering α) (number : Nat) : ReadM α := do
  let some found := numbering.inOrder[number]? <|> numbering.others.value? number
    | refuse s!"no {numbering.what} {number}"
  return found

/-! ### What an object holds -/

namespace Json

def field? (json : Json) (key : String) : Option Json :=
  match json with
  | .object fields => fields.lookup key
  | _ => none

def field (json : Json) (key : String) : ReadM Json := do
  let some found := json.field? key | refuse s!"no field {key}"
  return found

def number! (json : Json) (key : String) : ReadM Nat := do
  let .number value := json | refuse s!"{key} is of another form"
  return value
def text! (json : Json) (key : String) : ReadM String := do
  let .text value := json | refuse s!"{key} is of another form"
  return value
def truth! (json : Json) (key : String) : ReadM Bool := do
  let .truth value := json | refuse s!"{key} is of another form"
  return value
def items! (json : Json) (key : String) : ReadM (List Json) := do
  let .list items := json | refuse s!"{key} is of another form"
  return items

def numberAt (json : Json) (key : String) : ReadM Nat := do (← json.field key).number! key
def textAt (json : Json) (key : String) : ReadM String := do (← json.field key).text! key
def itemsAt (json : Json) (key : String) : ReadM (List Json) := do (← json.field key).items! key
/-- Whether the flag is stated and holds. -/
def flagAt (json : Json) (key : String) : ReadM Bool := do
  let some flag := json.field? key | return false
  flag.truth! key

def nameAt (json : Json) (key : String) : ReadM Name := do (← get).names.at (← json.numberAt key)
def termAt (json : Json) (key : String) : ReadM Term := do (← get).terms.at (← json.numberAt key)
def namesAt (json : Json) (key : String) : ReadM (List Name) := do
  (← json.itemsAt key).mapM fun item => do (← get).names.at (← item.number! key)
def levelsAt (json : Json) (key : String) : ReadM (List Level) := do
  (← json.itemsAt key).mapM fun item => do (← get).levels.at (← item.number! key)

end Json

/-! ### Names, levels, terms -/

def statedName (key : String) (json : Json) : ReadM Name := do
  match key with
  | "str" => return .str (← json.nameAt "pre") (← json.textAt "str")
  | "num" => return .num (← json.nameAt "pre") (← json.numberAt "i")
  | _ => refuse s!"no name is written {key}"

def statedLevel (key : String) (line : Json) : ReadM Level := do
  let sided (make : Level → Level → Level) : ReadM Level := do
    let [left, right] ← line.levelsAt key | refuse s!"{key} of two levels expected"
    return make left right
  match key with
  | "succ" => return .successor (← (← get).levels.at (← line.numberAt key))
  | "param" => return .parameter (← line.nameAt key)
  | "max" => sided .max
  | "imax" => sided .imax
  | _ => refuse s!"no level is written {key}"

/-- What the kernel doesn't see is left out: a binder's kind, a let's `nondep`. -/
def statedForm (key : String) (json : Json) : ReadM (Form Term) := do
  let binder (kind : Binder) : ReadM (Form Term) :=
    return .binder kind ⟨← json.nameAt "name"⟩ (← json.termAt "type") (← json.termAt "body")
  match key with
  | "app" => return .apply (← json.termAt "fn") (← json.termAt "arg")
  | "bvar" => return .bound (← json.number! key)
  | "const" => return .constant (← json.nameAt "name") (← json.levelsAt "us")
  | "lam" => binder .lambda
  | "forallE" => binder .pi
  | "sort" => return .sort (← (← get).levels.at (← json.number! key))
  | "letE" =>
    return .letIn ⟨← json.nameAt "name"⟩ (← json.termAt "type") (← json.termAt "value") (← json.termAt "body")
  | "proj" => return .projection (← json.nameAt "typeName") (← json.numberAt "idx") (← json.termAt "struct")
  | "natVal" =>
    let digits ← json.text! key
    let some value := digits.toNat? | refuse s!"a decimal number expected, not {digits}"
    return .natural value
  | "strVal" => return .text (← json.text! key)
  | "mdata" => return .marked (← json.termAt "expr")
  | _ => refuse s!"no term is written {key}"

/-! ### Verdicts -/

/-- The declaration's verdict; terms made on the way are forgotten, but for those a constant now consists of. `declared`
gives what the file states otherwise than the kernel made it, if anything. -/
def judge (name : Name) (all : List Name) (declared : ReadM (Option String)) : ReadM String := do
  let made := (← getThe State).made
  let holdFrom (count : Nat) : KernelM Unit := modify ({ · with held := count })
  holdFrom made
  let verdict ←
    try
      match ← declared with
      | none => pure s!"accepted {name}"
      | some difference => pure s!"differs {name}: {difference}"
    catch stop =>
      holdFrom made
      match stop with
      | .refused why => pure s!"refused {name}: {why}"
      | .gaveUp why =>
        modifyThe State fun state => { state with unsettled := all.foldl Set.including state.unsettled }
        pure s!"gave up {name}: {why}"
  forgetTerms
  return verdict

/-- Lean's kernel takes a function on numerals by its name alone, and so its verdict is given here too; but not in
silence. -/
def warningOf (name : Name) : KernelM (List String) := do
  if (← get).constants.contains name then
    let made := (← get).made
    modify ({ · with held := made })
    let odd ← oddSamples name
    forgetTerms
    if let sample :: _ := odd then
      return [s!"warning {name}: is computed as Lean's own, but is defined otherwise: on {sample}"]
  return []

def judgeConstant (constant : Constant) : ReadM (List String) := do
  let verdict ← judge constant.name [constant.name] do
    declare constant
    return none
  return verdict :: (← warningOf constant.name)

/-- The four parts of the quotient are four lines of the file and one declaration of the kernel. -/
def judgeQuotient (constant : Constant) : ReadM (List String) := do
  let verdict ← judge constant.name [constant.name] do
    unless (← getThe State).hasQuotients do declareQuotients
    let some made := (← getThe State).constants.find? constant.name | return some "is not made"
    return if made.parameters == constant.parameters && made.type == constant.type then none else some "type"
  return [verdict]

/-! ### Declarations -/

def safetyOf (json : Json) : ReadM Safety := do
  if (json.field? "safety").isNone then return if ← json.flagAt "isUnsafe" then .unsafe_ else .safe
  match ← json.textAt "safety" with
  | "safe" => return .safe
  | "partial" => return .partial_
  | "unsafe" => return .unsafe_
  | stated => refuse s!"no safety {stated}"

def hintOf (json : Json) : ReadM Hint := do
  match ← json.field "hints" with
  | .text "opaque" => return .last
  | .text "abbrev" => return .first
  | hints => return .height (← hints.numberAt "regular")

def statedConstant (json : Json) (form : ConstantForm) (safety : Safety := .safe) : ReadM Constant := do
  return { name := ← json.nameAt "name", parameters := ← json.namesAt "levelParams", type := ← json.termAt "type",
           form, safety }

/-- The first key whose stated value is not the one the kernel made; what the file leaves out is not compared. -/
def differing (json : Json) (made : List (String × (Nat ⊕ Bool))) : ReadM (Option String) :=
  made.findSomeM? fun (key, value) => do
    if (json.field? key).isNone then return none
    let same ← match value with
      | .inl number => pure <| (← json.numberAt key) == number
      | .inr flag => pure <| (← json.flagAt key) == flag
    return if same then none else some key

/-- What the file states of a constant otherwise than the kernel made it. -/
def constantDifference (json : Json) (made : Constant) : ReadM (Option String) := do
  let sameNames (key : String) (names : List Name) : ReadM (Option String) :=
    return if (← json.namesAt key) == names then none else some key
  if made.parameters != (← json.namesAt "levelParams") then return some "levelParams"
  if made.type != (← json.termAt "type") then return some "type"
  let isUnsafe := ("isUnsafe", .inr (made.safety == .unsafe_))
  match made.form with
  | .family facts =>
    let found ← differing json [isUnsafe, ("numParams", .inl facts.parameters), ("numIndices", .inl facts.indices),
      ("numNested", .inl facts.nested), ("isRec", .inr facts.recursive), ("isReflexive", .inr facts.reflexive)]
    if found.isSome then return found else sameNames "all" facts.all
  | .constructor facts =>
    let found ← differing json [isUnsafe, ("cidx", .inl facts.place), ("numParams", .inl facts.parameters),
      ("numFields", .inl facts.fields)]
    if found.isSome then return found
    return if (← json.nameAt "induct") == facts.family then none else some "induct"
  | .recursor facts =>
    let found ← differing json [isUnsafe, ("numParams", .inl facts.parameters), ("numIndices", .inl facts.indices),
      ("numMotives", .inl facts.motives), ("numMinors", .inl facts.minors), ("k", .inr facts.byTypeAlone)]
    if found.isSome then return found
    if let some key ← sameNames "all" facts.all then return some key
    let rules ← (← json.itemsAt "rules").mapM fun rule =>
      return (← rule.nameAt "ctor", ← rule.numberAt "nfields", ← rule.termAt "rhs")
    return if rules == facts.rules.map (fun rule => (rule.constructor, rule.fields, rule.value)) then none else some "rules"
  | _ => return some "is of another kind"

def judgeInductive (json : Json) : ReadM (List String) := do
  -- the lists by their names of format 3.1 or of 3.0
  let listed (key olderKey : String) := json.itemsAt (if (json.field? key).isSome then key else olderKey)
  let types ← listed "types" "inductiveVals"
  let constructors ← listed "ctors" "constructorVals"
  let recursors ← listed "recs" "recursorVals"
  let first :: _ := types | refuse "an inductive declaration of no type"
  -- the later ones first: of two of the same name that one is meant
  let constructorTypes ← constructors.reverse.mapM fun constructor =>
    return (← constructor.nameAt "name", ← constructor.termAt "type")
  let stated ← types.mapM fun type => do
    let constructors ← (← type.namesAt "ctors").mapM fun name => do
      let some type := constructorTypes.lookup name | refuse s!"no constructor {name}"
      return { name, type : StatedConstructor }
    return { name := ← type.nameAt "name", type := ← type.termAt "type", constructors : StatedType }
  let declaration := {
    levelParameters := ← first.namesAt "levelParams"
    count := ← first.numberAt "numParams"
    types := stated
    safety := if ← first.flagAt "isUnsafe" then .unsafe_ else .safe }
  let parts := types ++ constructors ++ recursors
  let verdict ← judge (← first.nameAt "name") (← parts.mapM (·.nameAt "name")) do
    declareInductive declaration
    parts.findSomeM? fun part => do
      let name ← part.nameAt "name"
      let some made := (← getThe State).constants.find? name | return some s!"{name} is not made"
      return (← constantDifference part made).map (s!"{name} {·}")
  return [verdict]

/-! ### Lines -/

def declaredBy (key : String) (json : Json) : ReadM (List String) := do
  match key with
  | "axiom" => judgeConstant (← statedConstant json .assumption (← safetyOf json))
  | "def" =>
    judgeConstant (← statedConstant json (.definition (← json.termAt "value") (← hintOf json)) (← safetyOf json))
  | "thm" => judgeConstant (← statedConstant json (.proof (← json.termAt "value")))
  | "opaque" => judgeConstant (← statedConstant json (.sealed (← json.termAt "value")) (← safetyOf json))
  | "quot" => judgeQuotient (← statedConstant json .quotient)
  | "inductive" => judgeInductive json
  | _ => refuse s!"nothing is declared by {key}"

/-- What a line says that is no declaration: a name, level or term beside its number. -/
def readNumbered (line : Json) (fields : List (String × Json)) (numberKey : String) : ReadM Unit := do
  let number ← line.numberAt numberKey
  let some (key, json) := fields.find? (·.1 != numberKey) | refuse s!"{numberKey} numbers nothing"
  match numberKey with
  | "in" =>
    let made ← statedName key json
    modify fun file => { file with names := file.names.add number made }
  | "il" =>
    let made ← statedLevel key line
    modify fun file => { file with levels := file.levels.add number made }
  | _ =>
    let made ← make (← statedForm key json)
    modify fun file => { file with terms := file.terms.add number made }

/-- The verdicts a line brings. The first line of a file is its description. -/
def readLine (text : String) : ReadM (List String) := do
  let line ← match Json.ofLine text with
    | .ok line => pure line
    | .error why => refuse why
  unless (← get).described do
    discard <| line.field "meta"
    modify ({ · with described := true })
    return []
  let .object fields := line | refuse "an object expected"
  if let some numberKey := ["ie", "in", "il"].find? fun key => (line.field? key).isSome then
    readNumbered line fields numberKey
    return []
  let [(key, json)] := fields | refuse "a declaration of one key expected"
  declaredBy key json

end Kernel
