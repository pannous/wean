import Certificates.Fingerprint
import Certificates.Axioms
/-! A certificate that carries its proof (notes/foolproof-certificates.md): a theorem with all it rests on, as text in the format of lean4export 3.1.
Who reads it believes nobody. Their own kernel checks each declaration, from nothing or on their own library, and the statement is compared with
their own, part by part: no key and no hash counts. -/
open Lean
namespace Certificates.Proof

def EXPORTER := "wean certificates"
def EXPORT_FORMAT := "3.1.0"
/-- The kernel answers these by running a program, not by a proof. -/
def BY_RUNNING : List Name := [``Lean.reduceBool, ``Lean.reduceNat]
/-- The parts of the quotient, which the kernel makes at once, and what has to stand before them. -/
def QUOTIENT : List Name := [``Quot, ``Quot.mk, ``Quot.lift, ``Quot.ind]
def BEFORE_QUOTIENT : Name := ``Eq

/-! ## Writing -/

structure Written where
  names : Std.HashMap Name Nat := {(.anonymous, 0)}
  levels : Std.HashMap Level Nat := {(.zero, 0)}
  terms : Std.HashMap Expr Nat := {}
  constants : NameSet := {}

structure Target where
  find : Name → Option ConstantInfo
  /-- what the reader's own library has, so that it is only named -/
  known : Name → Bool
  file : IO.FS.Handle
  /-- whether only what is claimed is written: a theorem without its proof and what that rests on -/
  proofless : Bool := false

abbrev WriteM := ReaderT Target (StateT Written IO)

def line (fields : List (String × Json)) : WriteM Unit := do (← read).file.putStrLn (Json.mkObj fields).compress

def writeName (n : Name) : WriteM Nat := do
  if let some i := (← get).names[n]? then return i
  let what ← match n with
    | .anonymous => return 0
    | .str before s => pure ("str", Json.mkObj [("pre", ← writeName before), ("str", s)])
    | .num before k => pure ("num", Json.mkObj [("pre", ← writeName before), ("i", k)])
  let i := (← get).names.size
  line [what, ("in", i)]
  modify fun w => { w with names := w.names.insert n i }
  return i

def writeLevel (l : Level) : WriteM Nat := do
  if let some i := (← get).levels[l]? then return i
  let what ← match l with
    | .zero => return 0
    | .succ a => pure ("succ", toJson (← writeLevel a))
    | .max a b => pure ("max", toJson [← writeLevel a, ← writeLevel b])
    | .imax a b => pure ("imax", toJson [← writeLevel a, ← writeLevel b])
    | .param n => pure ("param", toJson (← writeName n))
    | .mvar _ => throw <| .userError "a universe is left open"
  let i := (← get).levels.size
  line [what, ("il", i)]
  modify fun w => { w with levels := w.levels.insert l i }
  return i

/-- Without what the kernel does not read. -/
partial def plain (e : Expr) : Expr := e.replace fun
  | .mdata _ e => some (plain e)
  | .letE n t v b true => some (.letE n (plain t) (plain v) (plain b) false)
  | _ => none

def binderWord : BinderInfo → String
  | .default => "default"
  | .implicit => "implicit"
  | .strictImplicit => "strictImplicit"
  | .instImplicit => "instImplicit"

partial def writeTerm (e : Expr) : WriteM Nat := do
  if let some i := (← get).terms[e]? then return i
  let binder n t b (info : BinderInfo) : WriteM Json :=
    return .mkObj [("name", ← writeName n), ("type", ← writeTerm t), ("body", ← writeTerm b), ("binderInfo", binderWord info)]
  let what ← match e with
    | .mdata _ e => return ← writeTerm e
    | .bvar i => pure ("bvar", toJson i)
    | .sort l => pure ("sort", toJson (← writeLevel l))
    | .const n levels => pure ("const", .mkObj [("name", ← writeName n), ("us", toJson (← levels.mapM writeLevel))])
    | .app f a => pure ("app", .mkObj [("fn", ← writeTerm f), ("arg", ← writeTerm a)])
    | .lam n t b info => pure ("lam", ← binder n t b info)
    | .forallE n t b info => pure ("forallE", ← binder n t b info)
    | .letE n t v b nondep => pure ("letE", .mkObj [("name", ← writeName n), ("type", ← writeTerm t), ("value", ← writeTerm v), ("body", ← writeTerm b), ("nondep", nondep)])
    | .proj s i of => pure ("proj", .mkObj [("typeName", ← writeName s), ("idx", i), ("struct", ← writeTerm of)])
    | .lit (.natVal n) => pure ("natVal", toString n)
    | .lit (.strVal s) => pure ("strVal", s)
    | .fvar _ | .mvar _ => throw <| .userError "a term is left open"
  let i := (← get).terms.size
  line [what, ("ie", i)]
  modify fun w => { w with terms := w.terms.insert e i }
  return i

def hintOf : ReducibilityHints → Json
  | .opaque => "opaque"
  | .abbrev => "abbrev"
  | .regular n => .mkObj [("regular", n.toNat)]
def quotientWord : QuotKind → String
  | .type => "type"
  | .ctor => "ctor"
  | .lift => "lift"
  | .ind => "ind"

/-- What every constant has, and what this one has besides. -/
def constant (v : ConstantVal) (more : List (String × Json)) : WriteM Json := do
  let parameters ← v.levelParams.mapM writeName
  return .mkObj ([("name", toJson (← writeName v.name)), ("levelParams", toJson parameters), ("type", toJson (← writeTerm (plain v.type)))] ++ more)

def got (c : Name) : WriteM ConstantInfo := do
  let some info := (← read).find c | throw <| .userError s!"{c} is not known"
  if info.isUnsafe || info.isPartial then throw <| .userError s!"{c} is unsafe or partial"
  return info

/-- The recursors of a block: one for each of its types, and one for each type nested in them. -/
def recursorsOf (v : InductiveVal) : List Name :=
  let first := v.all.headD v.name
  v.all.map mkRecName ++ (List.range v.numNested).map fun i => first.str s!"rec_{i + 1}"

def writeBlock (v : InductiveVal) : WriteM Unit := do
  let mut types := #[]
  let mut ctors := #[]
  for name in v.all do
    let .inductInfo t ← got name | throw <| .userError s!"{name} is no inductive type"
    types := types.push (← constant t.toConstantVal [("numParams", toJson t.numParams), ("numIndices", toJson t.numIndices), ("all", toJson (← t.all.mapM writeName)),
      ("ctors", toJson (← t.ctors.mapM writeName)), ("numNested", toJson t.numNested), ("isRec", t.isRec), ("isUnsafe", false), ("isReflexive", t.isReflexive)])
    for ctor in t.ctors do
      let .ctorInfo c ← got ctor | throw <| .userError s!"{ctor} is no constructor"
      ctors := ctors.push (← constant c.toConstantVal [("induct", toJson (← writeName c.induct)), ("cidx", toJson c.cidx), ("numParams", toJson c.numParams), ("numFields", toJson c.numFields), ("isUnsafe", false)])
  let recursors ← (recursorsOf v).mapM fun name => do
    let .recInfo r ← got name | throw <| .userError s!"{name} is no recursor"
    let rules ← r.rules.mapM fun rule => return Json.mkObj [("ctor", ← writeName rule.ctor), ("nfields", rule.nfields), ("rhs", ← writeTerm (plain rule.rhs))]
    constant r.toConstantVal [("all", toJson (← r.all.mapM writeName)), ("numParams", toJson r.numParams), ("numIndices", toJson r.numIndices), ("numMotives", toJson r.numMotives),
      ("numMinors", toJson r.numMinors), ("rules", toJson rules), ("k", r.k), ("isUnsafe", false)]
  line [("inductive", .mkObj [("types", toJson types), ("ctors", toJson ctors), ("recs", toJson recursors)])]

/-- A constant after all that it rests on. -/
partial def writeConstant (c : Name) : WriteM Unit := do
  if (← get).constants.contains c || (← read).known c then return
  let info ← got c
  let begun (names : List Name) : WriteM Unit := modify fun w => { w with constants := names.foldl .insert w.constants }
  let beneath : WriteM Unit := do
    for name in ← IO.ofExcept ((below (← read).find info).mapError IO.userError) do writeConstant name
  match info with
  | .ctorInfo v => writeConstant v.induct; begun [c]
  | .recInfo v => writeConstant (v.all.headD c); begun [c]
  | .inductInfo v => begun v.all; beneath; writeBlock v
  | .quotInfo _ =>
    begun QUOTIENT
    writeConstant BEFORE_QUOTIENT
    for name in QUOTIENT do
      let .quotInfo v ← got name | throw <| .userError s!"{name} is no part of the quotient"
      line [("quot", ← constant v.toConstantVal [("kind", quotientWord v.kind)])]
  | .axiomInfo v => begun [c]; beneath; line [("axiom", ← constant v.toConstantVal [("isUnsafe", false)])]
  | .thmInfo v =>
    begun [c]
    if (← read).proofless then
      (reached v.type {}).toList.forM writeConstant
      return ← line [("thm", ← constant v.toConstantVal [])]
    beneath
    line [("thm", ← constant v.toConstantVal [("value", ← writeTerm (plain v.value)), ("all", toJson (← v.all.mapM writeName))])]
  | .opaqueInfo v => begun [c]; beneath; line [("opaque", ← constant v.toConstantVal [("value", ← writeTerm (plain v.value)), ("isUnsafe", false), ("all", toJson (← v.all.mapM writeName))])]
  | .defnInfo v =>
    begun [c]
    beneath
    line [("def", ← constant v.toConstantVal [("value", ← writeTerm (plain v.value)), ("hints", hintOf v.hints), ("safety", "safe"), ("all", toJson (← v.all.mapM writeName))])]

/-- What the modules hold with all that they import. -/
def libraryOf (modules : Array Name) : IO Environment := importModules (modules.map ({ module := · })) {}
/-- What a file says of itself: the modules that it leaves out. -/
def KNOWN := "known"

/-- Writes a file: what it says of itself, then the constants. How many these are. -/
def writeFile (path : System.FilePath) (more : List (String × Json)) (target : IO.FS.Handle → Target) (constants : WriteM Unit) : IO Nat := do
  IO.FS.withFile path .write fun handle => do
    let work : WriteM Unit := do
      line [("meta", .mkObj <| more ++ [("exporter", .mkObj [("name", EXPORTER), ("version", EXPORT_FORMAT)]), ("lean", .mkObj [("githash", Lean.githash), ("version", Lean.versionString)]), ("format", .mkObj [("version", EXPORT_FORMAT)])])]
      constants
    return (← (work.run (target handle)).run {}).2.constants.size

def theoremIn (env : Environment) (theoremName : Name) : IO TheoremVal := do
  let some (.thmInfo v) := env.find? theoremName | throw <| .userError s!"{theoremName} is no theorem here"
  return v

/-- Writes a theorem with all it rests on, but for what the known modules hold; how many constants these are. -/
def writeTheorem (file : System.FilePath) (env : Environment) (theoremName : Name) (known : Array Name := #[]) : IO Nat := do
  discard <| theoremIn env theoremName
  let library ← libraryOf known
  let more := if known.isEmpty then [] else [(KNOWN, toJson (known.map toString))]
  writeFile file more ({ find := env.find?, known := fun c => !known.isEmpty && library.contains c, file := · }) (writeConstant theoremName)

/-- What the kernel knows by its name. -/
def knownByName : List Name := KERNEL_CONSTANTS.map (·.1) ++ KERNEL_OPERATIONS ++ TEXT_PARTS ++ QUOTIENT ++ [BEFORE_QUOTIENT]

/-- Writes what a proof is to be of, under the name that the theorem has there: all that the claim means, what the kernel knows by its
name, and the axioms that are allowed; the theorem comes last, and no proof is written. How many constants these are. -/
def writeStatement (file : System.FilePath) (env : Environment) (theoremName provenAs : Name) : IO Nat := do
  let v ← theoremIn env theoremName
  let claimed := .thmInfo { v with name := provenAs }
  let find (c : Name) := if c == provenAs then some claimed else env.find? c
  writeFile file [] ({ find, known := fun _ => false, file := ·, proofless := true }) do
    ((knownByName ++ PLAIN_AXIOMS.map (·.1)).filter env.contains).forM writeConstant
    writeConstant provenAs

/-! ## Reading: the file is by an adversary -/

/-- What is said of a proof. -/
inductive Answer where
  | proven
  | refused
  /-- the kernel came to no end: that says nothing of the proof -/
  | undecided
deriving BEq, ToJson, FromJson

structure Refusal where
  answer : Answer := .refused
  why : String
def refuse {α : Type} (why : String) : Except Refusal α := .error { why }
instance : MonadLift (Except String) (Except Refusal) := ⟨fun said => said.mapError fun why => { why }⟩

structure Taken where
  env : Kernel.Environment
  names : Array Name := #[.anonymous]
  levels : Array Level := #[.zero]
  terms : Array Expr := #[]

abbrev ReadM := StateT Taken (Except Refusal)

def field (json : Json) (key : String) : ReadM Json := json.getObjVal? key
def as (α : Type) [FromJson α] (json : Json) (key : String) : ReadM α := do fromJson? (← field json key)
def at_ (what : String) (all : Array α) (i : Nat) : ReadM α := do
  let some found := all[i]? | refuse s!"no {what} {i}"
  return found
def nameAt (json : Json) (key : String) : ReadM Name := do at_ "name" (← get).names (← as Nat json key)
def namesAt (json : Json) (key : String) : ReadM (List Name) := do (← as (List Nat) json key).mapM fun i => do at_ "name" (← get).names i
def levelAt (i : Nat) : ReadM Level := do at_ "level" (← get).levels i
def termAt (json : Json) (key : String) : ReadM Expr := do at_ "term" (← get).terms (← as Nat json key)

/-- Numbers go up one by one, so that nothing is stated twice. -/
def next (key : String) (json : Json) (size : Nat) : ReadM Unit := do
  let i ← as Nat json key
  unless i == size do refuse s!"{key} {i} is not the next number, {size}"

def refuseRunning (name : Name) : ReadM Unit := if BY_RUNNING.contains name then refuse s!"{name} is answered by running a program" else return

def readTerm (key : String) (what : Json) : ReadM Expr := do
  match key with
  | "bvar" => return .bvar (← fromJson? what)
  | "sort" => return .sort (← levelAt (← fromJson? what))
  | "const" =>
    let name ← nameAt what "name"
    refuseRunning name
    return .const name (← (← as (List Nat) what "us").mapM levelAt)
  | "app" => return .app (← termAt what "fn") (← termAt what "arg")
  | "lam" => return .lam (← nameAt what "name") (← termAt what "type") (← termAt what "body") .default
  | "forallE" => return .forallE (← nameAt what "name") (← termAt what "type") (← termAt what "body") .default
  | "letE" => return .letE (← nameAt what "name") (← termAt what "type") (← termAt what "value") (← termAt what "body") false
  | "proj" => return .proj (← nameAt what "typeName") (← as Nat what "idx") (← termAt what "struct")
  | "natVal" =>
    let some n := (← fromJson? what : String).toNat? | refuse "a number is no number"
    return .lit (.natVal n)
  | "strVal" => return .lit (.strVal (← fromJson? what))
  | _ => refuse s!"no term is written {key}"

def constantAt (json : Json) : ReadM ConstantVal := return { name := ← nameAt json "name", levelParams := ← namesAt json "levelParams", type := ← termAt json "type" }

/-- What an inductive declaration says; what the kernel makes of it is not read. -/
def inductiveAt (json : Json) : ReadM Declaration := do
  let types ← as (List Json) json "types"
  let some first := types.head? | refuse "an inductive declaration of no type"
  let ctors ← (← as (List Json) json "ctors").mapM constantAt
  let stated ← types.mapM fun type => do
    let named ← (← namesAt type "ctors").mapM fun name => do
      let [ctor] := ctors.filter (·.name == name) | refuse s!"{name} is not stated once"
      return { name, type := ctor.type : Constructor }
    let v ← constantAt type
    return { name := v.name, type := v.type, ctors := named : InductiveType }
  let parameters ← as Nat first "numParams"
  -- the kernels read 32 bits of it
  unless parameters < UInt32.size do refuse s!"{parameters} parameters are more than a kernel can count"
  let levelParameters ← namesAt first "levelParams"
  -- and have one for the whole block
  for type in types do
    unless (← as Nat type "numParams") == parameters && (← namesAt type "levelParams") == levelParameters do refuse "the types of a block have other parameters"
  return .inductDecl levelParameters parameters stated false

def declarationAt (key : String) (json : Json) : ReadM Declaration := do
  match key with
  | "axiom" => return .axiomDecl { ← constantAt json with isUnsafe := false }
  | "thm" => return .thmDecl { ← constantAt json with value := ← termAt json "value" }
  | "opaque" => return .opaqueDecl { ← constantAt json with value := ← termAt json "value", isUnsafe := false }
  | "def" => return .defnDecl { ← constantAt json with value := ← termAt json "value", hints := ← hint (← field json "hints"), safety := .safe }
  | "inductive" => inductiveAt json
  | "quot" => return .quotDecl
  | _ => refuse s!"nothing is declared by {key}"
where hint (json : Json) : ReadM ReducibilityHints := match json with
  | .str "opaque" => return .opaque
  | .str "abbrev" => return .abbrev
  | json => return .regular (← as Nat json "regular").toUInt32

/-- The kernel's answer to a declaration. -/
def declare (declaration : Declaration) : ReadM Unit := do
  let names := declaration.getNames
  names.forM refuseRunning
  -- four lines, one declaration
  if declaration matches .quotDecl && ((← get).env.find? ``Quot matches some (.quotInfo _)) then return
  match (← get).env.addDeclCore 0 0 declaration none with
  | .ok env => modify ({ · with env })
  | .error why =>
    let name := names.headD ``Quot
    if why matches .deterministicTimeout | .excessiveMemory | .deepRecursion | .interrupted then throw { answer := .undecided, why := s!"the kernel comes to no end with {name}" }
    refuse s!"the kernel refuses {name}"

def readLine (text : String) : ReadM Unit := do
  let json ← Json.parse text
  let fields := (← json.getObj?).toList
  let rest (numbered : String) : ReadM (String × Json) := do
    let [one] := fields.filter (·.1 != numbered) | refuse "a line says more than one thing"
    return one
  if (json.getObjVal? "in").isOk then
    next "in" json (← get).names.size
    let (key, what) ← rest "in"
    let made ← match key with
      | "str" => return ← push (.str (← nameAt what "pre") (← as String what "str"))
      | "num" => pure (.num (← nameAt what "pre") (← as Nat what "i"))
      | _ => refuse s!"no name is written {key}"
    push made
  else if (json.getObjVal? "il").isOk then
    next "il" json (← get).levels.size
    let (key, what) ← rest "il"
    let two (make : Level → Level → Level) : ReadM Level := do
      let [a, b] ← (fromJson? what : Except String (List Nat)) | refuse s!"{key} is of two levels"
      return make (← levelAt a) (← levelAt b)
    let made ← match key with
      | "succ" => pure (.succ (← levelAt (← fromJson? what)))
      | "max" => two .max
      | "imax" => two .imax
      | "param" => pure (.param (← nameAt json "param"))
      | _ => refuse s!"no level is written {key}"
    modify fun t => { t with levels := t.levels.push made }
  else if (json.getObjVal? "ie").isOk then
    next "ie" json (← get).terms.size
    let (key, what) ← rest "ie"
    let made ← readTerm key what
    modify fun t => { t with terms := t.terms.push made }
  else
    let [(key, what)] := fields | refuse "a line says more than one thing"
    declare (← declarationAt key what)
where push (name : Name) : ReadM Unit := modify fun t => { t with names := t.names.push name }

/-- The modules that a file leaves out, if this line is what it says of itself. -/
def leavesOut? (text : String) : Option (Array String) := do
  let json ← (Json.parse text).toOption
  let said ← (json.getObjVal? "meta").toOption
  return ((said.getObjValAs? (Array String) KNOWN).toOption).getD #[]

/-- The environment that the kernel makes of a file, from nothing, or from what the reader's own library has of the modules that the file
leaves out and the reader names too. -/
def environmentOf (file : System.FilePath) (known : Array Name) : ExceptT Refusal IO Kernel.Environment := ExceptT.mk do
  IO.FS.withFile file .read fun handle => do
    let first ← handle.getLine
    let some left := leavesOut? first | return refuse "the first line does not say what this file is"
    if let some other := left.find? fun name => !known.any (·.toString == name) then
      return .error { answer := .undecided, why := s!"the file leaves out what {other} has: with --known {other} that is taken from the reader's own library" }
    let env ← if left.isEmpty then mkEmptyEnvironment else libraryOf (known.filter fun name => left.contains name.toString)
    (go handle { env := env.toKernelEnv }).run
where
  -- a refusal is thrown: one that is returned from the loop would hold what was taken, and each line would copy it
  go (handle : IO.FS.Handle) (taken : Taken) : ExceptT Refusal IO Kernel.Environment := do
    let mut taken := taken
    let mut place := 1
    repeat
      let text ← handle.getLine
      if text.isEmpty then break
      place := place + 1
      match (readLine text).run taken with
      | .ok (_, after) => taken := after
      | .error { answer, why } => throw { answer, why := s!"line {place}: {why}" }
    return taken.env

/-! ## Comparing -/

/-- Why two constants of one name do not mean the same by themselves, if so. A theorem counts by its type. -/
def differing (mine theirs : ConstantInfo) : Option String :=
  let same (a b : Expr) := plain a == plain b
  if mine.levelParams != theirs.levelParams then some "its universes" else
  if !same mine.type theirs.type then some "its type" else
  match mine, theirs with
  | .thmInfo _, .thmInfo _ => none
  | .axiomInfo a, .axiomInfo b => if a.isUnsafe == b.isUnsafe then none else some "its safety"
  | .defnInfo a, .defnInfo b => if a.safety == b.safety && same a.value b.value then none else some "its value"
  | .opaqueInfo a, .opaqueInfo b => if a.isUnsafe == b.isUnsafe && same a.value b.value then none else some "its value"
  | .quotInfo a, .quotInfo b => if quotientWord a.kind == quotientWord b.kind then none else some "its kind"
  | .inductInfo a, .inductInfo b => if a.numParams == b.numParams && a.all == b.all && a.ctors == b.ctors && a.isUnsafe == b.isUnsafe then none else some "its block"
  | .ctorInfo a, .ctorInfo b => if a.induct == b.induct && a.cidx == b.cidx then none else some "its place"
  | .recInfo a, .recInfo b => if a.all == b.all then none else some "its block"
  | _, _ => some "its kind"

/-- What a constant's meaning rests on. -/
def meaningOf (find : Name → Option ConstantInfo) (info : ConstantInfo) : Except String (List Name) := do
  match info with
  | .thmInfo v => return (reached v.type {}).toList
  | .inductInfo v => return (← below find info).toList ++ v.all ++ v.ctors
  | .ctorInfo v => return v.induct :: (← below find info).toList
  | .recInfo v => return v.all ++ (← below find info).toList
  | _ => return (← below find info).toList

/-- Fails unless each of the constants, with all that its meaning rests on, is the same on both sides. How many were compared. -/
def assertSame (mine theirs : Name → Option ConstantInfo) (roots : List Name) : Except String Nat := do
  let mut left := roots
  let mut seen : NameSet := {}
  repeat
    let c :: rest := left | break
    left := rest
    if seen.contains c then continue
    seen := seen.insert c
    let some a := mine c | throw s!"{c} is not known to the reader"
    let some b := theirs c | throw s!"{c} is not in the proof"
    if let some what := differing a b then throw s!"{c} is another one for the reader: {what}"
    left := (← meaningOf mine a) ++ left
  return seen.size

structure Verdict where
  axioms : Array Name
  compared : Nat

/-- Whether the file proves, under the second name, what the reader's own environment states under the first: for this reader, by this kernel. -/
def prove (file : System.FilePath) (reader : Environment) (theoremName provenAs : Name) (known : Array Name) : IO (Except Refusal Verdict) := ExceptT.run do
  let some mine := reader.find? theoremName | throw { answer := .undecided, why := s!"the reader states no theorem {theoremName}" }
  unless mine matches .thmInfo _ do throw { answer := .undecided, why := s!"{theoremName} is no theorem for the reader" }
  let env ← environmentOf file known
  let answer : Except Refusal Verdict := do
    let some theirs := env.find? provenAs | refuse s!"the file has no theorem {provenAs}"
    unless theirs matches .thmInfo _ do refuse s!"the file has no theorem {provenAs}"
    let axioms ← ((axiomsOf provenAs).run.run { find := env.find? } |>.run' {} |>.run : Except String _)
    if let some other := axioms.find? fun name => !PLAIN_AXIOMS.any (·.1 == name) then refuse s!"it rests on the axiom {other}"
    if let some what := differing mine theirs then refuse s!"{provenAs} is another one for the reader: {what}"
    let roots := (← meaningOf reader.find? mine) ++ axioms.toList ++ knownByName.filter fun name => (env.find? name).isSome
    return { axioms, compared := (← assertSame reader.find? env.find? roots) + 1 }
  MonadExcept.ofExcept answer

end Certificates.Proof
