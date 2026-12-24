import Lean
import Certificates.Sha256
/-! The fingerprint of a statement (notes/certificates.md): a sha256 over the statement and over everything its constants mean. -/
open Lean
namespace Certificates

/-- The first bytes of whatever is hashed; another way of writing needs another version. -/
def FORMAT := "wean fingerprint 1"

/-- What the kernel computes with by its name and not by its body: their names count, as an axiom's do. -/
def KERNEL_OPERATIONS : List Name := [``Nat.add, ``Nat.sub, ``Nat.mul, ``Nat.pow, ``Nat.gcd, ``Nat.div, ``Nat.mod, ``Nat.beq, ``Nat.ble, ``Nat.land, ``Nat.lor,
  ``Nat.xor, ``Nat.shiftLeft, ``Nat.shiftRight, ``Lean.reduceBool, ``Lean.reduceNat]
/-- What a text or a number in a term stands for: the kernel finds them by these names. -/
def TEXT_PARTS : List Name := [``String, ``String.ofList, ``List, ``List.nil, ``List.cons, ``Char, ``Char.ofNat, ``Nat]
def NUMBER_PARTS : List Name := [``Nat]

/-- The parts of a level or term, their own parts by the places where they were written. -/
inductive Node where
  | zero
  | successor (level : Nat)
  | maximum (left right : Nat)
  | impredicative (left right : Nat)
  | parameter (place : Nat)
  | variable (index : Nat)
  | sort (level : Nat)
  | constant (is : Digest) (levels : List Nat)
  /-- a type of the block that is being hashed -/
  | member (place : Nat) (levels : List Nat)
  | apply (function argument : Nat)
  | function (domain body : Nat)
  | product (domain body : Nat)
  | define (type value body : Nat)
  | number (is : List Digest) (value : Nat)
  | text (is : List Digest) (value : String)
  | field (structure_ : Digest) (place : Nat) (of : Nat)
  /-- a field of a type of the block that is being hashed -/
  | memberField (structure_ : Nat) (place : Nat) (of : Nat)
  deriving BEq, Hashable

namespace Write
/-- Seven bits a byte, the lowest first, and the eighth says that more follow: however big, a number ends by itself. -/
def number (n : Nat) (bytes : ByteArray) : ByteArray :=
  if n < 128 then bytes.push n.toUInt8 else number (n / 128) (bytes.push (n % 128 + 128).toUInt8)
def text (s : String) (bytes : ByteArray) : ByteArray := number s.utf8ByteSize bytes ++ s.toUTF8
def list (write : α → ByteArray → ByteArray) (all : List α) (bytes : ByteArray) : ByteArray := all.foldl (init := number all.length bytes) fun bytes x => write x bytes
def name (n : Name) : ByteArray → ByteArray := list (all := n.components) fun
  | .str _ s, bytes => text s (bytes.push 1)
  | .num _ i, bytes => number i (bytes.push 2)
  | .anonymous, bytes => bytes.push 0
def node (n : Node) (bytes : ByteArray) : ByteArray :=
  let write (tag : UInt8) (parts : List Nat) := parts.foldl (init := bytes.push tag) fun bytes part => number part bytes
  let digests := list Digest.pushTo
  match n with
  | .zero => write 1 []
  | .successor l => write 2 [l]
  | .maximum a b => write 3 [a, b]
  | .impredicative a b => write 4 [a, b]
  | .parameter i => write 5 [i]
  | .variable i => write 6 [i]
  | .sort l => write 7 [l]
  | .constant is levels => list number levels (is.pushTo (write 8 []))
  | .member i levels => list number levels (write 9 [i])
  | .apply f a => write 10 [f, a]
  | .function t b => write 11 [t, b]
  | .product t b => write 12 [t, b]
  | .define t v b => write 13 [t, v, b]
  | .number is n => number n (digests is (write 14 []))
  | .text is s => text s (digests is (write 15 []))
  | .field s i e => number e (number i (s.pushTo (write 16 [])))
  | .memberField s i e => write 17 [s, i, e]
end Write

/-- What is written of one constant: each different part once, in the order in which a walk from the left ends with it, so that neither sharing
in memory nor a name of a binder shows in the bytes. -/
structure Writing where
  parameters : List Name
  /-- universes that get their place where they are first met -/
  unplaced : List Name := []
  block : List Name := []
  bytes : ByteArray := .empty
  places : Std.HashMap Node Nat := {}
  levels : Std.HashMap Level Nat := {}
  terms : Std.HashMap Expr Nat := {}

/-- The fingerprints known so far, or why there is none. -/
abbrev Table := Std.HashMap Name (Except String Digest)
/-- Where constants are looked up. In the public view of a module a constant whose body is hidden looks like an axiom: its kind as it was declared
tells them apart. -/
structure View where
  find : Name → Option ConstantInfo
  declaredAs : Name → Option ConstantKind := fun c => .ofConstantInfo <$> find c
  /-- what is known already of constants whose bodies are not at hand -/
  known : Name → Option (Except String Digest) := fun _ => none
  knownAxioms : Name → Option (Except String (Array Name)) := fun _ => none
instance : Coe (Name → Option ConstantInfo) View := ⟨fun find => { find }⟩
def viewOf (env : Environment) : View := { find := env.find?, declaredAs := getOriginalConstKind? env }
abbrev FingerprintM := ReaderT View (StateM Table)
abbrev WriteM := StateT Writing (ExceptT String FingerprintM)

def place (n : Node) : WriteM Nat := modifyGet fun w =>
  match w.places[n]? with
  | some i => (i, w)
  | none => (w.places.size, { w with places := w.places.insert n w.places.size, bytes := Write.node n w.bytes })

def writeLevel (l : Level) : WriteM Nat := do
  if let some i := (← get).levels[l]? then return i
  let i ← match l with
    | .zero => place .zero
    | .succ a => place (.successor (← writeLevel a))
    | .max a b => do place (.maximum (← writeLevel a) (← writeLevel b))
    | .imax a b => do place (.impredicative (← writeLevel a) (← writeLevel b))
    | .param n => do
      if (← get).unplaced.contains n then modify fun w => { w with parameters := w.parameters ++ [n], unplaced := w.unplaced.erase n }
      let some i := (← get).parameters.idxOf? n | throw s!"the universe {n} is not declared"
      place (.parameter i)
    | .mvar _ => throw "a universe is left open"
  modify fun w => { w with levels := w.levels.insert l i }
  return i

/-- What a hash is taken of: the format, what is hashed, and the rest. -/
def written (kind : String) (rest : ByteArray → ByteArray) : ByteArray := rest (Write.text kind (Write.text FORMAT .empty))
def hashed (kind : String) (rest : ByteArray → ByteArray) : Digest := sha256 (written kind rest)

/-- What the table has under a name, or what is made now and kept there. While it is made, whoever asks for it is told that it rests on itself. -/
def remembered (key : Name) (make : ExceptT String FingerprintM Digest) : ExceptT String FingerprintM Digest := ExceptT.mk do
  if let some known := (← getThe Table)[key]? <|> (← read).known key then return known
  modifyThe Table (·.insert key (.error s!"{key} is defined by itself"))
  let made ← make.run
  modifyThe Table (·.insert key made)
  return made

mutual
/-- The fingerprint of a constant, from the table where it was asked before. -/
partial def constantFingerprint (c : Name) : ExceptT String FingerprintM Digest := remembered c (freshFingerprint c)
partial def freshFingerprint (c : Name) : ExceptT String FingerprintM Digest := do
  let some info := (← read).find c | throw s!"{c} is not known"
  if info.isUnsafe || info.isPartial then throw s!"{c} is unsafe or partial"
  match info with
  | .axiomInfo v => match (← read).declaredAs c with
    | some .axiom => declared "axiom" v.toConstantVal (some c) []
    | some .thm => declared "theorem" v.toConstantVal none []
    | _ => throw s!"the body of {c} is hidden here"
  | .thmInfo v => declared "theorem" v.toConstantVal none []
  | .defnInfo v => declared "definition" v.toConstantVal (if KERNEL_OPERATIONS.contains c then some c else none) [v.value]
  | .opaqueInfo v => declared "opaque" v.toConstantVal (some c) [v.value]
  | .quotInfo v => declared "quotient" v.toConstantVal (some c) []
  | .inductInfo v =>
    let some i := v.all.idxOf? c | throw s!"{c} is not in its own block"
    return hashed "inductive" (Write.number i ∘ (← blockFingerprint v).pushTo)
  | .ctorInfo v =>
    let some (.inductInfo type) := (← read).find v.induct | throw s!"{v.induct} is no inductive type"
    unless type.ctors[v.cidx]? == some c do throw s!"{c} is no constructor of {v.induct}"
    return hashed "constructor" (Write.number v.cidx ∘ (← constantFingerprint v.induct).pushTo)
  | .recInfo v =>
    let some (.inductInfo type) := v.all.head?.bind (← read).find | throw s!"{c} is a recursor of nothing"
    return hashed "recursor" ((← declared "recursor's type" v.toConstantVal (some c) []).pushTo ∘ (← blockFingerprint type).pushTo)
/-- A declaration by its kind, its name where that counts, its type and what it is defined as. -/
partial def declared (kind : String) (v : ConstantVal) (name : Option Name) (values : List Expr) : ExceptT String FingerprintM Digest :=
  hashTerms kind v.levelParams [] (Write.list Write.name name.toList) (v.type :: values)
/-- All types of a block with their constructors; one of its own types stands there by its place. The block of `v` is kept under the name of its
first type and a mark that no name of Lean has. -/
partial def blockFingerprint (v : InductiveVal) : ExceptT String FingerprintM Digest := remembered (.num (.str (v.all.headD v.name) "") 0) do
  let mut names := []
  let mut types := []
  for type in v.all do
    let some (.inductInfo t) := (← read).find type | throw s!"{type} is no inductive type"
    unless t.all == v.all && t.levelParams == v.levelParams && t.numParams == v.numParams && !t.isUnsafe do throw s!"the block of {type} does not agree with itself"
    names := names ++ [type :: t.ctors]
    types := types ++ [t.type]
    for ctor in t.ctors do
      let some (.ctorInfo c) := (← read).find ctor | throw s!"{ctor} is no constructor"
      unless c.levelParams == v.levelParams && !c.isUnsafe do throw s!"the block of {type} does not agree with itself"
      types := types ++ [c.type]
  hashTerms "block" v.levelParams v.all (Write.list (Write.list Write.name) names ∘ Write.number v.numParams) types
partial def hashTerms (kind : String) (parameters block : List Name) (head : ByteArray → ByteArray) (terms : List Expr) : ExceptT String FingerprintM Digest :=
  return sha256 (← termBytes kind parameters block head terms).1
/-- How many universes there are, the head, how many parts, the parts, and at which places the terms themselves are; and the universes in the order
in which they are numbered. -/
partial def termBytes (kind : String) (parameters block : List Name) (head : ByteArray → ByteArray) (terms : List Expr) (byAppearance := false) :
    ExceptT String FingerprintM (ByteArray × List Name) := do
  if parameters.eraseDups.length != parameters.length then throw "a universe is declared twice"
  let (places, w) ← (terms.mapM writeTerm).run { parameters := if byAppearance then [] else parameters, unplaced := if byAppearance then parameters else [], block }
  return (written kind fun bytes => Write.list Write.number places (Write.number w.places.size (head (Write.number w.parameters.length bytes)) ++ w.bytes), w.parameters)
partial def writeTerm (e : Expr) : WriteM Nat := do
  if let some i := (← get).terms[e]? then return i
  let i ← match e with
    | .mdata _ e => writeTerm e
    | .bvar i => place (.variable i)
    | .sort l => place (.sort (← writeLevel l))
    | .const c levels => do
      let levels ← levels.mapM writeLevel
      match (← get).block.idxOf? c with
      | some i => place (.member i levels)
      | none => place (.constant (← constantFingerprint c) levels)
    | .app f a => do place (.apply (← writeTerm f) (← writeTerm a))
    | .lam _ t b _ => do place (.function (← writeTerm t) (← writeTerm b))
    | .forallE _ t b _ => do place (.product (← writeTerm t) (← writeTerm b))
    | .letE _ t v b _ => do place (.define (← writeTerm t) (← writeTerm v) (← writeTerm b))
    | .lit (.natVal n) => do place (.number (← NUMBER_PARTS.mapM (constantFingerprint ·)) n)
    | .lit (.strVal s) => do place (.text (← TEXT_PARTS.mapM (constantFingerprint ·)) s)
    | .proj s i e => do
      let e ← writeTerm e
      match (← get).block.idxOf? s with
      | some s => place (.memberField s i e)
      | none => place (.field (← constantFingerprint s) i e)
    | .fvar _ => throw "it is about a variable that is not bound"
    | .mvar _ => throw "it has a hole"
  modify fun w => { w with terms := w.terms.insert e i }
  return i
end

/-- The bytes that stand for a closed statement over the universes `parameters`, or why there are none. Those that it uses are
numbered as they are first met; one that it does not use is none of its own. That it is a proposition is the caller's to know. -/
def statementBytes (parameters : List Name) (statement : Expr) : ExceptT String FingerprintM (ByteArray × List Name) := do
  if statement.hasLooseBVars then throw "it is about a variable that is not bound"
  termBytes "statement" parameters [] id [statement] (byAppearance := true)
/-- With the universes that the statement uses, in the order in which the fingerprint numbers them. -/
def statementWithUniverses (parameters : List Name) (statement : Expr) : ExceptT String FingerprintM (Digest × List Name) := do
  let (bytes, universes) ← statementBytes parameters statement
  return (sha256 bytes, universes)
def statementFingerprint (parameters : List Name) (statement : Expr) : ExceptT String FingerprintM Digest := Prod.fst <$> statementWithUniverses parameters statement

/-- Every constant that the kernel knows by its name, with Lean's own fingerprint. Where one of them is another, everything can be proven from
no axiom, and nothing is certified. -/
def KERNEL_CONSTANTS : List (Name × String) := [
  (``Nat, "79b48d04e1dd5fef7eb1314c4a656dca08e31c00a24726b90efcaf4a28cbbbfa"),
  (``Nat.zero, "189a8182b194bd940f4bc5060714b61b4ee31b00f9d7f651683eb83b9f4a6bbc"),
  (``Nat.succ, "8e60a12e091d0d6d10fa33e2417269c9b0b15fdfe3914956d906d4496e467c48"),
  (``Bool, "da90fdf2480e9cd4156d4576fa5dfac963b7293dc89b7111f46373c4ef6b49d2"),
  (``Bool.false, "9f2441940791e10eb98f37e81450515b6be117d76c5bcea3268121572cdc38c5"),
  (``Bool.true, "08a2f377aefb98b3cc9eb9602dcf78b764b492d6a692e91bd1dd9cae4d626387"),
  (``String, "59847792aa99b89f411a267d31b98686c59b8bb19cb18520a068a94cd6be00b1"),
  (``String.ofList, "31ab9f6e6978e8cde3ec85340b39dc74eea68b11c3252c47fd5e02438252ad0c"),
  (``List, "bab5ee9ac2c54d7400cda1d60d5206dc81d80db82d76f2eab58a4cab3341f5d1"),
  (``List.nil, "08a423d97055ba2bfdc63a6c0696ade43045f310220ec26de94f541994f14f6f"),
  (``List.cons, "c7787fbd29ca174ea47c4f7110a9f97d4ad983c1cbf2820f7be88d4dc02188f8"),
  (``Char, "3ace73178bd123b69474e846b46ad6b29f254db631d0ccd930d82ad8645a4742"),
  (``Char.ofNat, "e39063e220db9ca7ebfa92ff945dd3f8ba109b8b29e5a5fd665988dc362d9d3e"),
  (``Eq, "762bcc03a1850327471d3807048da447a36821e64f3701827542e8bc91419fdd"),
  (``Eq.refl, "b91b4105ea99da4f3008a42d5896bf83bef2d8e0f2c1370aff55adca26d74284"),
  (``Quot, "1d02acfaefea6931289416c300c6f5fa28966941b2df22f2a18aa3089a4a7451"),
  (``Quot.mk, "01bb82dbb71301e55d02d152a679a56579417ce5f787c2112e1598c4a728e74e"),
  (``Quot.lift, "d78828da1d13d77a7a51263d37249ded36a9af36a0d5a068bec335cd207c2167"),
  (``Quot.ind, "5e5172ee4b4adb91dcdc0433b47dea5075997a34ee92d10986c9340f58e740a2"),
  (``Nat.add, "643f1b95de68c757d3b6395603aeef467693230ed48f070af1d70aaba5d79e9b"),
  (``Nat.sub, "94d0eeba6c622f61ec3ba2bfed30888bc03f98fb9803d45b8c361cf1885a68d8"),
  (``Nat.mul, "72c20001bf7cdbb23eb2d6d569734aaeffeae1a2751130daf63e4b9d6f075929"),
  (``Nat.pow, "89f00ddd19f19fad3376405a58c38792fc1bc69ea06e924ec10cc3080e89532e"),
  (``Nat.gcd, "c25dcc8f2f313fd7adac3b9fb0d64dca384773a9d4753ccae782cf19cc54b13e"),
  (``Nat.div, "5b8fe917adae1ae4e957054c5d95261a0bdf2421c208467a911c22119024d33f"),
  (``Nat.mod, "a50f24f2363fc5761948d73277ccab3fcb7927b75777197a7288b6b32eac7c67"),
  (``Nat.beq, "05cb438a76a3e80d52ee0a96e854516396b834b34854f8863ff30ed29970eb90"),
  (``Nat.ble, "8e1356041d570373ffe075c03baedd95421d7a7a839c4fd7af45989c726c0c44"),
  (``Nat.land, "15d856bb77b348bfb8e080ddf829bb89a89470e034a250273c8b4329034296db"),
  (``Nat.lor, "a29298add77844de2b3ad8cc3cd62ec426ab7dc7f317cbd2234b9c7746b33897"),
  (``Nat.xor, "8dabe1beac0ca8e532d4324fe8b3569fde655f4243fcbaa9decf2d1b9c2db248"),
  (``Nat.shiftLeft, "49d04469a3899dffc71117c9e870d9eba4f1e64607d40fc5addeed78f1d7e2c8"),
  (``Nat.shiftRight, "e3bef996e4b5e0c2933210658ec27c7f1f7e835b98a1955b12606376dd4ab91b"),
  (``Lean.reduceBool, "78179ee16aea15227a2ccf526b08768c668f21f0ddef3af6de1877d2ffd947b3"),
  (``Lean.reduceNat, "420feecc849acd34ee6073876139ad187c71b1a4d0d93eb3dc5c828949e25bc9")]
/-- The axioms that a certificate needs no reader's leave for. -/
def PLAIN_AXIOMS : List (Name × String) := [
  (``propext, "87e41bc5879f39d6e0c8840963859a358149bdc0be02849a19b14cc9cb10b20e"),
  (``Quot.sound, "c9adba22036370938905a405dfeb6f435c5d17df41fdee46a75d5e914abf04b0"),
  (``Classical.choice, "79c8421f9e4260c17b8181b3c4a21cc68e8d4f810ad43e3939764c68a8a1a7b8")]

/-- Whether a constant is there and is not what the table says. -/
def differs (expected : Name × String) : FingerprintM Bool := do
  if ((← read).find expected.1).isNone then return false
  match ← (constantFingerprint expected.1).run with
  | .ok found => return toString found != expected.2
  | .error _ => return true
/-- Refuses an environment in which the kernel computes with something that is not Lean's. -/
def assertKernel : ExceptT String FingerprintM Unit := do
  for expected in KERNEL_CONSTANTS do
    if ← ExceptT.lift (differs expected) then throw s!"{expected.1}, which the kernel knows by its name, is not Lean's here"
end Certificates
