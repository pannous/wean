import Lean.Environment
import Lean.AddDecl
open Lean

/-! A program that adds declarations to an empty environment and asks the kernel about terms. -/

def said : Kernel.Exception → String
  | .unknownConstant _ name => s!"unknown constant {name}"
  | .alreadyDeclared _ name => s!"already declared {name}"
  | .declTypeMismatch _ _ given => s!"declaration type mismatch {given}"
  | .declHasMVars _ name term => s!"holes in {name}: {term}"
  | .declHasFVars _ name term => s!"free variables in {name}: {term}"
  | .funExpected _ _ term => s!"function expected {term}"
  | .typeExpected _ _ term => s!"type expected {term}"
  | .letTypeMismatch _ _ name given expected => s!"let {name} {given} {expected}"
  | .exprTypeMismatch _ _ term expected => s!"type of {term} {expected}"
  | .appTypeMismatch _ _ term function argument => s!"application {term} {function} {argument}"
  | .invalidProj _ _ term => s!"projection {term}"
  | .thmTypeIsNotProp _ name type => s!"no proposition {name} {type}"
  | .other text => text
  | .deterministicTimeout => "timeout"
  | .excessiveMemory => "memory"
  | .deepRecursion => "recursion"
  | .interrupted => "interrupted"

def nat : Expr := .const `N []
def succ (term : Expr) : Expr := .app (.const `N.succ []) term
def zero : Expr := .const `N.zero []
def numeral (n : Nat) : Expr := n.repeat succ zero
def arrow (domain body : Expr) : Expr := .forallE `a domain body .default

def natural : Declaration := .inductDecl [] 0 [{ name := `N, type := .sort 1, ctors := [⟨`N.zero, nat⟩, ⟨`N.succ, .forallE `n nat nat .default⟩] }] false
def equality : Declaration := .inductDecl [`u] 2 [{
  name := `Same, type := .forallE `α (.sort (.param `u)) (arrow (.bvar 0) (arrow (.bvar 1) (.sort 0))) .implicit
  ctors := [⟨`Same.refl, .forallE `α (.sort (.param `u)) (.forallE `x (.bvar 0) (mkApp3 (.const `Same [.param `u]) (.bvar 1) (.bvar 0) (.bvar 0)) .default) .implicit⟩] }] false
def define (name : Name) (type value : Expr) : Declaration :=
  .defnDecl { name, levelParams := [], type, value, hints := .regular 1, safety := .safe }
/-- By recursion on the second. -/
def plus : Declaration := define `plus (arrow nat (arrow nat nat)) <| .lam `x nat (.lam `y nat
  (mkApp4 (.const `N.rec [1]) (.lam `n nat nat .default) (.bvar 1) (.lam `n nat (.lam `ih nat (succ (.bvar 0)) .default) .default) (.bvar 0)) .default) .default
def same (left right : Expr) : Expr := mkApp3 (.const `Same [1]) nat left right
def sum (left right : Expr) : Expr := mkApp2 (.const `plus []) left right
def claim (name : Name) (left right : Expr) : Declaration :=
  .thmDecl { name, levelParams := [], type := same left right, value := mkApp2 (.const `Same.refl [1]) nat right }

def main : IO Unit := do
  let mut env ← mkEmptyEnvironment
  for (name, declaration) in [("N", natural), ("N again", natural), ("Same", equality), ("plus", plus),
      ("3+4=7", claim `right (sum (numeral 3) (numeral 4)) (numeral 7)), ("3+4=8", claim `wrong (sum (numeral 3) (numeral 4)) (numeral 8)),
      ("60+60=120", claim `large (sum (numeral 60) (numeral 60)) (numeral 120)),
      ("unknown", define `u nat (.const `nothing [])), ("loose", define `l nat (.bvar 0)), ("hole", define `h nat (.mvar ⟨`m⟩)),
      ("function", define `f nat (.app zero zero)), ("let", define `g nat (.letE `x nat nat (.bvar 0) false)), ("quotients", .quotDecl),
      ("negative", .inductDecl [] 0 [{ name := `B, type := .sort 1, ctors := [⟨`B.mk, arrow (arrow (.const `B []) nat) (.const `B [])⟩] }] false)] do
    match env.addDeclCore 0 0 declaration none with
    | .ok added => env := added; IO.println s!"{name}: added"
    | .error why => IO.println s!"{name}: {said why}"
  for name in [`N.rec, `Same.rec, `N.succ, `plus] do
    let some information := env.find? name | IO.println s!"no {name}"
    IO.println s!"{name} {information.levelParams} : {information.type}"
    if let .recInfo facts := information then for rule in facts.rules do IO.println s!"  {rule.ctor} {rule.nfields} {rule.rhs}"
  let context := ({} : LocalContext).mkLocalDecl ⟨`x⟩ `x nat |>.mkLetDecl ⟨`y⟩ `y nat (succ (.fvar ⟨`x⟩))
  for term in [sum (.fvar ⟨`x⟩) (numeral 2), .fvar ⟨`y⟩, sum (numeral 1) (.fvar ⟨`y⟩), .lam `z nat (sum (.bvar 0) (.fvar ⟨`y⟩)) .implicit, .app zero (.fvar ⟨`x⟩), .fvar ⟨`w⟩] do
    IO.println s!"{term}"
    match Kernel.whnf env context term with
    | .ok made => IO.println s!"  reduces to {made}"
    | .error why => IO.println s!"  reduced: {said why}"
    match Kernel.check env context term with
    | .ok made => IO.println s!"  is of type {made}"
    | .error why => IO.println s!"  checked: {said why}"
    match Kernel.isDefEq env context term (succ (sum (.fvar ⟨`x⟩) (numeral 1))) with
    | .ok made => IO.println s!"  {made}"
    | .error why => IO.println s!"  compared: {said why}"
