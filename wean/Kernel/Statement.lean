import wean.Kernel.Export

/-!
Whether a file proves what a reader states (notes/foolproof-certificates.md "The judge that counts"). Both are texts of
lean4export's format. The reader's is only read; the last constant in it is the theorem, or every theorem in it is asked for. The other is by an adversary: the
kernel checks all of it from nothing, and then each constant that the statement rests on has to be the reader's.
-/

namespace Kernel
open Lean (Name)

/-- What a proof may rest on without a proof: the axioms of Lean's own library. -/
def plainAxioms : List Name := [`propext, `Quot.sound, `Classical.choice]
/-- What the kernel takes a number and a text for. -/
def numberParts : List Name := [`Nat]
def textParts : List Name := [`String, `String.ofList, `List, `List.nil, `List.cons, `Char, `Char.ofNat, `Nat]

/-- Whether the kernel makes something of the name alone, whatever the file has under it. -/
def isKnownByName (name : Name) : Bool :=
  (NatOperation.named? name).isSome || textParts.contains name ||
    [`Nat.zero, `Nat.succ, `Bool, `Bool.false, `Bool.true, `Lean.reduceBool, `Lean.reduceNat, `Eq, `Quot, `Quot.mk, `Quot.lift,
      `Quot.ind].contains name

/-! ### What a constant rests on -/

/-- The constants in the terms and in all their parts; without recursion, as the terms are an adversary's. -/
def namesIn (terms : List Term) : List Name := Id.run do
  let mut left := terms
  let mut seen : Set Term := {}
  let mut names := []
  repeat
    let term :: rest := left | break
    left := rest
    if seen.contains term then continue
    seen := seen.including term
    names := match term.form with
      | .constant name _ => name :: names
      | .projection family _ _ => family :: names
      | .natural _ => numberParts ++ names
      | .text _ => textParts ++ names
      | _ => names
    left := term.form.fold left fun left part _ => part :: left
  return names

/-- What is declared with a constant or beside it, besides what its terms name. -/
def ConstantForm.companions : ConstantForm → List Name
  | .family facts => facts.all ++ facts.constructors
  | .constructor facts => [facts.family]
  | .recursor facts => facts.family :: facts.all
  | _ => []

/-- What the meaning of a constant rests on: of a theorem only its type. -/
def Constant.meaning (constant : Constant) : List Name :=
  constant.form.companions ++ namesIn (if constant.form matches .proof _ then [constant.type] else constant.terms)

/-- What it rests on with its proof. -/
def Constant.grounds (constant : Constant) : List Name := constant.form.companions ++ namesIn constant.terms

/-- The constants reached from these, each once. -/
def reached (roots : List Name) (beneath : Constant → List Name) : KernelM (List Constant) := do
  let mut left := roots
  let mut seen : Set Name := {}
  let mut found := []
  repeat
    let name :: rest := left | break
    left := rest
    if seen.contains name then continue
    seen := seen.including name
    let some constant := (← get).constants.find? name | refuse s!"{name} is not in the proof"
    found := constant :: found
    left := beneath constant ++ left
  return found

/-! ### The comparison -/

/-- Why a constant is another one than was stated, if it is. How willingly a definition is unfolded is no part of its meaning. -/
def Stated.difference (stated : Stated) (made : Constant) : ReadM (Option String) := do
  match stated, made.form with
  | .family json, .family _ | .constructor json, .constructor _ | .recursor json, .recursor _ => constantDifference json made
  | .constant mine, form =>
    if mine.parameters != made.parameters then return some "levelParams"
    if mine.type != made.type then return some "type"
    if mine.safety != made.safety then return some "safety"
    let same := match mine.form, form with
      | .assumption, .assumption | .quotient, .quotient | .proof _, .proof _ => true
      | .definition mine _, .definition made _ | .sealed mine, .sealed made => mine == made
      | _, _ => false
    return if same then none else some "kind or value"
  | _, _ => return some "kind"

/-- Which theorems of the statement the proof has to have. -/
inductive Asked where
  /-- The one that the statement ends with; others in it belong to what it means. -/
  | last
  | all

/-- What is said when all is as it was stated. -/
structure Proven where
  names : List Name
  axioms : List Name
  compared : Nat

/-- Of a proof whose every line the kernel has accepted: whether it is one of the theorems asked for. -/
def provesStated (asked : Asked) : ReadM Proven := do
  let theorem? : Name × Stated → Option Name
    | (name, .constant { form := .proof _, .. }) => some name
    | _ => none
  let stated := (← get).stated.records
  let names ← match asked with
    | .last =>
      let some name := stated.back?.bind theorem? | refuse "the statement ends with no theorem"
      pure [name]
    | .all => pure (stated.toList.filterMap theorem?)
  if names.isEmpty then refuse "the statement has no theorem"
  let axioms := (← reached names Constant.grounds).filterMap fun constant =>
    if constant.form matches .assumption then some constant.name else none
  if let some other := axioms.find? (!plainAxioms.contains ·) then refuse s!"it rests on the axiom {other}"
  let known := (← getThe State).constants.records.toList.filterMap fun constant =>
    if isKnownByName constant.name then some constant.name else none
  let compared ← reached (names ++ axioms ++ known) Constant.meaning
  compared.forM fun constant => do
    let some stated := (← get).stated.value? constant.name | refuse s!"{constant.name} is not in the statement"
    if let some what ← stated.difference constant then refuse s!"{constant.name} is another one than was stated: {what}"
    unless constant.safety == .safe do refuse s!"{constant.name} is not safe"
  return { names, axioms, compared := compared.length }

/-- What ends a proof that has this among its verdicts. What a file says otherwise than the kernel made it changes nothing, as
only what was made is compared; nor does a function on numerals of another definition, as it is compared too. -/
def Verdict.stop? : Verdict → Option Stop
  | .refused name why => some (.refused (.other s!"{name}: {why}"))
  | .gaveUp name why => some (.gaveUp (.other s!"{name}: {why}"))
  | .accepted _ | .differs .. | .odd .. => none

inductive Answer where
  | proven (proof : Proven)
  | stopped (why : Stop)
  /-- The reader's own text is no statement. -/
  | unstated (why : Stop)

def answer (asked : Asked) (statement proof : System.FilePath) : IO Answer := do
  let read (path : System.FilePath) (state : State) (declared : String → Json → ReadM (List Verdict)) :=
    IO.FS.withFile path .read fun input =>
      readLines input (fun verdicts => return verdicts.findSome? Verdict.stop?) { strictly := true } state declared
  let (stopped, stated, state) ← read statement {} statedBy
  if let some why := stopped then return .unstated why
  let (stopped, _, state) ← read proof { state with held := state.made } declaredBy
  if let some why := stopped then return .stopped why
  match (provesStated asked).run stated |>.run {} |>.run state with
  | .ok (proven, _) _ => return .proven proven
  | .error why _ => return .stopped why

end Kernel
