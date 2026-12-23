import Certificates.Axioms
/-! Which statements have one fingerprint and which have different ones: what is read as one must be one to the kernel, whatever stands around it. -/
open Lean Elab Command Certificates

abbrev Lookup := View
def ask (find : Lookup) (what : FingerprintM α) : α := (what.run find).run' {} |>.run
def asked (find : Lookup) (c : Name) : Except String Digest := do
  let some (.defnInfo d) := find.find c | throw s!"{c} is no statement"
  ask find (statementFingerprint d.levelParams d.value).run
def fail (message : String) : CommandElabM Unit := logError message
def lookup : CommandElabM Lookup := return viewOf (← getEnv)

elab "#same " a:ident b:ident : command => do
  match asked (← lookup) a.getId, asked (← lookup) b.getId with
  | .ok x, .ok y => unless x == y do fail s!"{a.getId} and {b.getId} are one statement"
  | .error e, _ | _, .error e => fail e
elab "#differ " a:ident b:ident : command => do
  match asked (← lookup) a.getId, asked (← lookup) b.getId with
  | .ok x, .ok y => if x == y then fail s!"{a.getId} and {b.getId} are two statements"
  | .error e, _ | _, .error e => fail e
elab "#refused " a:ident : command => do
  if let .ok x := asked (← lookup) a.getId then fail s!"{a.getId} has the fingerprint {x}"

-- names of binders, how arguments are given, metadata and hints do not count, nor what a definition is called
def names₁ : Prop := ∀ x y : Nat, x + y = y + x
def names₂ : Prop := ∀ {a : Nat} (b : Nat), a + b = b + a
#same names₁ names₂
def twice (n : Nat) := n + n
@[irreducible] def double (m : Nat) := m + m
def next (n : Nat) := n.succ
def called₁ : Prop := ∀ n, twice n = 2 * n
def called₂ : Prop := ∀ n, double n = 2 * n
#same called₁ called₂
-- universes stand by their place
def universes₁.{u, v} : Prop := ∀ (α : Type u) (β : Type v) (a : α) (b : β), (a, b).1 = a
def universes₂.{v, u} : Prop := ∀ (α : Type v) (β : Type u) (a : α) (b : β), (a, b).1 = a
def universes₃.{v, u} : Prop := ∀ (α : Type u) (β : Type v) (a : α) (b : β), (a, b).1 = a
def universes₄.{u} : Prop := ∀ (α : Type u) (β : Type u) (a : α) (b : β), (a, b).1 = a
#same universes₁ universes₂
#same universes₁ universes₃
#differ universes₁ universes₄
-- but a definition is given its universes by their places
set_option linter.checkUnivs false
def first.{u, v} : Type (max u v) := Unit → PUnit.{u + 1} × PUnit.{v + 1} × ULift.{u} Nat
def second.{v, u} : Type (max u v) := Unit → PUnit.{u + 1} × PUnit.{v + 1} × ULift.{u} Nat
def given₁ : Prop := ∀ x : first.{0, 1}, x = x
def given₂ : Prop := ∀ x : second.{0, 1}, x = x
def given₃ : Prop := ∀ x : second.{1, 0}, x = x
#differ given₁ given₂
#differ given₁ given₃
-- `let` and `have` are one to the kernel: type_checker.cpp never asks let_nondep, only the quick look at equality in expr_eq_fn.cpp does
def lets₁ : Prop := let x := 1; ∀ y : Nat, x = y
def lets₂ : Prop := have x := 1; ∀ y : Nat, x = y
#same lets₁ lets₂
-- the order and depth of variables
def variables₁ : Prop := ∀ x y : Nat, x ≤ y
def variables₂ : Prop := ∀ x y : Nat, y ≤ x
#differ variables₁ variables₂
-- what cannot be unfolded is what it is called
axiom one : Nat
axiom other : Nat
def axioms₁ : Prop := one = one
def axioms₂ : Prop := one = other
def axioms₃ : Prop := other = other
#differ axioms₁ axioms₂
#differ axioms₁ axioms₃
opaque hidden : Nat := 1
opaque secret : Nat := 1
def opaque₁ : Prop := hidden = hidden
def opaque₂ : Prop := hidden = secret
#differ opaque₁ opaque₂
-- equal types under two names, and equal constructors in two orders
inductive Coin where | head | tail
inductive Side where | head | tail
def types₁ : Prop := Coin = Coin
def types₂ : Prop := Coin = Side
def constructors₁ : Prop := Coin.head = Coin.head
def constructors₂ : Prop := Coin.head = Coin.tail
#differ types₁ types₂
#differ constructors₁ constructors₂
def recursors₂ : Prop := ∀ c : Coin, Coin.rec (motive := fun _ => Nat) 0 1 c = 0
def recursors₃ : Prop := ∀ c : Side, Side.rec (motive := fun _ => Nat) 0 1 c = 0
#differ recursors₂ recursors₃
-- types of one block, by their place in it
mutual
inductive Even : Nat → Prop | zero : Even 0 | next : Odd n → Even (n + 1)
inductive Odd : Nat → Prop | next : Even n → Odd (n + 1)
end
def blocks₁ : Prop := ∀ n, Even n
def blocks₂ : Prop := ∀ n, Odd n
#differ blocks₁ blocks₂
-- a type nested in others has one too
inductive Tree where | node : List Tree → Tree
def nested₁ : Prop := ∀ t : Tree, ∃ l, t = .node l
def nested₂ : Prop := ∀ t : Tree, ∃ l, .node l = t
#differ nested₁ nested₂
-- names whose texts read alike
inductive «A.B» : Type
inductive A.B : Type
inductive «A.1» : Type
def written₁ : Prop := «A.B» = «A.B»
def written₂ : Prop := A.B = A.B
#differ written₁ written₂
-- fields of a structure
structure Pair where (left right : Nat)
def fields₁ : Prop := ∀ p : Pair, p.left = 0
def fields₂ : Prop := ∀ p : Pair, p.right = 0
#differ fields₁ fields₂
-- two instances of one class
@[reducible] def zeroFirst : Inhabited Nat := ⟨0⟩
@[reducible] def oneFirst : Inhabited Nat := ⟨1⟩
def instances₁ : Prop := @default Nat zeroFirst = 0
def instances₂ : Prop := @default Nat oneFirst = 0
#differ instances₁ instances₂
-- one body with two types
def typed₁ : Nat → Nat := fun x => x
def typed₂ : Nat → id Nat := fun x => x
def bodies₁ : Prop := typed₁ = typed₁
def bodies₂ : Prop := typed₂ = typed₂
#differ bodies₁ bodies₂
-- numbers and texts
def numbers₁ : Prop := (nat_lit 1) = (nat_lit 1)
def numbers₂ : Prop := (nat_lit 1) = (nat_lit 2)
def numbers₃ : Prop := (nat_lit 1) = Nat.succ Nat.zero
def numbers₄ : Prop := (nat_lit 128) = (nat_lit 128)
def numbers₅ : Prop := (nat_lit 128) = (nat_lit 0x100000080)
def texts₁ : Prop := "1" = "1"
def texts₂ : Prop := "1" = "2"
#differ numbers₁ numbers₂
#differ numbers₁ numbers₃
#differ numbers₄ numbers₅
#differ texts₁ texts₂
-- a proof inside a statement counts by what it proves
theorem small₁ : 0 < 2 := by decide
theorem small₂ : 0 < 2 := Nat.lt_of_lt_of_le Nat.zero_lt_one (Nat.le_succ 1)
def proofs₁ : Prop := (⟨0, small₁⟩ : Fin 2) = 0
def proofs₂ : Prop := (⟨0, small₂⟩ : Fin 2) = 0
#same proofs₁ proofs₂
-- the quotient and its parts
def quotients₁ : Prop := ∀ (r : Nat → Nat → Prop) (a : Nat), Quot.mk r a = Quot.mk r a
def quotients₂ : Prop := ∀ (r : Nat → Nat → Prop) (a : Nat), Quot.mk r a = Quot.mk r 0
#differ quotients₁ quotients₂
-- what has none
unsafe def danger : Nat := 0
unsafe def refused₁ : Prop := danger = 0
partial def endless (n : Nat) : Nat := endless (n + 1)
#refused refused₁

/-- An environment in which some constants are others. -/
def forged (find : Lookup) (changes : List ConstantInfo) : Lookup := { find := fun n => changes.find? (·.name == n) <|> find.find n }
def changed (c : Name) (value : Name) : CommandElabM ConstantInfo := do
  let some (.defnInfo d) := (← getEnv).find? c | throwError "{c} is no definition"
  let some (.defnInfo v) := (← getEnv).find? value | throwError "{value} is no definition"
  return .defnInfo { d with value := v.value }

run_cmd
  -- under one name something else: the statement above it is another
  let find ← lookup
  let forgery := forged find [← changed ``twice ``next]
  if (asked find ``called₁).toOption == (asked forgery ``called₁).toOption then fail "a changed definition goes unseen"
  -- the kernel computes with Nat.add by its name: where that is not Lean's, nothing is certified
  for (operation, value) in [(``Nat.add, ``Nat.mul), (``Nat.gcd, ``Nat.add), (``String.ofList, ``Nat.add)] do
    if let .ok _ := ask (forged find [← changed operation value]) assertKernel.run then fail s!"a forged {operation} goes unseen"
  let some (.inductInfo natural) := find.find ``Nat | fail "no Nat"
  if let .ok _ := ask (forged find [.inductInfo { natural with ctors := natural.ctors.reverse }]) assertKernel.run then fail "a forged Nat goes unseen"
  if let .error e := ask find assertKernel.run then fail e
  -- one that has the body of Nat.add is not computed with, and the other way round
  let some (.defnInfo add) := find.find ``Nat.add | fail "no Nat.add"
  let renamed := forged find [.defnInfo { add with name := `plus }]
  if (ask renamed (constantFingerprint `plus).run).toOption == (ask renamed (constantFingerprint ``Nat.add).run).toOption then fail "an operation of the kernel goes by its body"
  -- a definition that rests on itself, a statement with a hole, a variable, a universe that nobody declared or declared twice
  let itself := forged find [.defnInfo { add with name := `loop, value := .const `loop [] }]
  let refusals : List (Lookup × List Name × Expr) := [(itself, [], .const `loop []), (find, [], .mvar ⟨`hole⟩), (find, [], .fvar ⟨`x⟩), (find, [], .bvar 0),
    (find, [], .sort (.param `u)), (find, [`u, `u], .sort (.param `u)), (find, [], .const `nowhere [])]
  for (find, parameters, e) in refusals do
    if let .ok _ := ask find (statementFingerprint parameters e).run then fail s!"{e} has a fingerprint"
  -- in a module's public view a definition without its body looks like an axiom, and a theorem too: the one has no fingerprint, the other its own
  let public_ (c : Name) (kind : ConstantKind) : Lookup := match find.find c with
    | some i => { find := (forged find [.axiomInfo { i.toConstantVal with isUnsafe := false }]).find, declaredAs := fun n => if n == c then some kind else find.declaredAs n }
    | none => find
  if let .ok _ := asked (public_ ``twice .defn) ``called₁ then fail "a hidden body goes unseen"
  unless (asked (public_ ``small₁ .thm) ``proofs₁).toOption == (asked find ``proofs₁).toOption do fail "a theorem in the public view is another"
  -- a universe that is declared and not used is none of the statement's
  let some (.defnInfo d) := find.find ``universes₁ | fail "no universes₁"
  unless (ask find (statementFingerprint (`w :: d.levelParams) d.value).run).toOption == (asked find ``universes₁).toOption do fail "an unused universe counts"
  -- the order in which the universes are numbered comes with the fingerprint
  unless (ask find (statementWithUniverses [`w, `v, `u] (.forallE `α (.sort (.param `u)) (.sort (.param `v)) .default)).run).toOption.map (·.2) == some [`u, `v] do
    fail "the universes are not in the order in which they are met"
  -- shared in memory or not, it is one term
  let n := mkNatLit 7
  let shared := mkApp2 (.const ``Nat.add []) n n
  let apart := mkApp2 (.const ``Nat.add []) (mkNatLit 7) (.mdata {} (mkNatLit 7))
  unless (ask find (statementFingerprint [] shared).run).toOption == (ask find (statementFingerprint [] apart).run).toOption do fail "sharing shows"

-- what a proof rests on: through its lemmas, through its statement and through the types of what it names
theorem plain : 1 + 1 = 2 := rfl
theorem extensional (p q : Prop) (h : p ↔ q) : p = q := propext h
theorem through : True = True := extensional _ _ .rfl
axiom assumed : one = 1
theorem byLemma : one = 1 := assumed
theorem aboutAxiom : one = one := rfl
theorem literal : "a" = "a" := rfl
theorem number : (nat_lit 5) = (nat_lit 5) := rfl
set_option warn.sorry false in
theorem unproven : 1 = 2 := sorry
theorem compiled : 10 * 10 = 100 := by native_decide
inductive Holds : one = 1 → Prop | intro : Holds assumed
theorem byConstructor (h : Holds assumed) : h = h := rfl
def rests (find : Name → Option ConstantInfo) (c : Name) : Except String (List Name) := Array.toList <$> (((axiomsOf c).run.run find).run' {}).run

run_cmd
  let find := (← getEnv).find?
  for (c, expected) in [(``plain, []), (``extensional, [``propext]), (``through, [``propext]), (``byLemma, [``assumed, ``one]), (``aboutAxiom, [``one]),
      (``number, []), (``unproven, [``sorryAx]), (``byConstructor, [``assumed, ``one])] do
    match rests find c with
    | .ok found => unless found.length == expected.length && expected.all found.contains do fail s!"{c} rests on {found}"
    | .error e => fail e
  -- what the compiler says is an axiom of its own name, and none of the plain ones
  match rests find ``compiled with
  | .ok found => if found.all (PLAIN_AXIOMS.map (·.1)).contains then fail "native_decide's axiom goes unseen"
  | .error e => fail e
  -- a literal in a proof needs all that the kernel unfolds it to
  for (c, missing) in [(``literal, ``String.ofList), (``literal, ``Char.ofNat), (``number, ``Nat)] do
    if let .ok _ := rests (fun n => if n == missing then none else find n) c then fail s!"{c} passes without {missing}"

def hexadecimal (bytes : ByteArray) : String :=
  bytes.foldl (init := "") fun (all : String) (b : UInt8) => (all.push (Nat.digitChar (b.toNat / 16))).push (Nat.digitChar (b.toNat % 16))
def isStatement (find : Lookup) (c : Name) : Bool := match find.find c with
  | some (.defnInfo d) => d.type.isProp && d.safety == .safe
  | _ => false
/-- The test vectors: each statement of this file with its bytes and their sha256. -/
elab "#vectors" : command => do
  let find ← lookup
  let names := (← getEnv).constants.map₂.toList.map (·.1) |>.filter (isStatement find)
  for c in names.toArray.qsort (·.toString < ·.toString) do
    let some (.defnInfo d) := find.find c | fail s!"{c} is no statement"
    match (ask find (statementBytes d.levelParams d.value).run : Except String (ByteArray × List Name)) with
    | .ok (bytes, _) => IO.println s!"{c}\t{hexadecimal bytes}\t{sha256 bytes}"
    | .error e => fail e
#vectors
