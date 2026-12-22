import Lean.Util.ReplaceExpr
import Lean.Util.FindExpr
/-! The functions on terms that Lean has in C++, on terms made at random: natively and as WebAssembly, the lines agree. -/
open Lean

abbrev Dice := StateM UInt64
def roll (sides : Nat) : Dice Nat := do
  let seed := (← get) * 6364136223846793005 + 1442695040888963407
  set seed
  return (seed >>> 33).toNat % sides

def names : Array Name := #[`a, `b, `a.c, `x, .num `a 3, .num .anonymous 7, `Nat, `y.a, .str (.num `a 3) "z"]
def nameAt : Dice Name := return names[← roll names.size]!

def level : Nat → Dice Level
  | 0 => do match ← roll 3 with
    | 0 => return .zero
    | 1 => return .param (← nameAt)
    | _ => return .mvar ⟨← nameAt⟩
  | depth + 1 => do match ← roll 5 with
    | 0 => return .succ (← level depth)
    | 1 => return .max (← level depth) (← level depth)
    | 2 => return .imax (← level depth) (← level depth)
    | _ => level 0

def infos : Array BinderInfo := #[.default, .implicit, .strictImplicit, .instImplicit]

/-- A term whose parts come from those made before, so that it shares them. -/
def term (made : Array Expr) : Dice Expr := do
  let part : Dice Expr := return made[← roll made.size]!
  match ← roll 14 with
  | 0 => return .bvar (← roll 6)
  | 1 => return .fvar ⟨← nameAt⟩
  | 2 => return .mvar ⟨← nameAt⟩
  | 3 => return .sort (← level 3)
  | 4 => return .const (← nameAt) [← level 2, ← level 1]
  | 5 => return .lit (.natVal (← roll 5))
  | 6 => return .lit (.strVal "a\"b")
  | 7 => return .mdata (KVMap.empty.insert (← nameAt) (.ofNat (← roll 3)) |>.insert `flag (.ofBool ((← roll 2) == 0))) (← part)
  | 8 => return .proj (← nameAt) (← roll 3) (← part)
  | 9 => return .lam (← nameAt) (← part) (← part) infos[← roll 4]!
  | 10 => return .forallE (← nameAt) (← part) (← part) infos[← roll 4]!
  | 11 => return .letE (← nameAt) (← part) (← part) (← part) ((← roll 2) == 0)
  | _ => return .app (← part) (← part)

def terms : Nat → Dice (Array Expr)
  | 0 => return #[.bvar 0, .bvar 1, .bvar 2, .fvar ⟨`a⟩, .mvar ⟨`b⟩]
  | count + 1 => do
    let made ← terms count
    return made.push (← term (made.extract (made.size - 25) made.size))

def show' (e : Expr) : String := s!"{e.hash} {UInt64.toNat e.data} {if e.approxDepth < 7 then e.dbgToString else ""}"
def line (name : String) (e : Expr) : IO Unit := IO.println s!"{name} {show' e}"

def main : IO Unit := do
  let made := (terms 600).run' 42 |>.run
  let values := #[Expr.fvar ⟨`a⟩, .app (.bvar 0) (.bvar 2), .mvar ⟨`b⟩, .const `Nat [], .fvar ⟨`a.c⟩]
  for e in made, i in 0...made.size do
    line s!"{i}" e
    line "one" (e.instantiate1 values[1]!)
    line "all" (e.instantiate values)
    line "reversed" (e.instantiateRev values)
    line "range" (e.instantiateRange 1 4 values)
    line "reversed range" (e.instantiateRevRange 1 4 values)
    line "abstract" (e.abstract values)
    line "abstract some" (e.abstractRange 1 values)
    line "lift" (e.liftLooseBVars 1 3)
    line "lower" (e.lowerLooseBVars 2 1)
    line "replaced" (e.replace fun | .const .. => some (.bvar 1) | .proj .. => some (.lit (.natVal 1)) | _ => none)
    let found := e.find? (·.isLit)
    let step := e.findExt? fun part => if part.isLet then .done else if part.isAppOf `a then .found else .visit
    IO.println s!"found {found.map show'} {step.map show'} {(List.range 7).map e.hasLooseBVar}"
    let other := made[i * 7919 % made.size]!
    let near := e.replace fun | .lit (.natVal 0) => some (.lit (.natVal 4)) | _ => none
    let renamed := e.replace fun | .lam _ t b _ => some (.lam `renamed t b .default) | _ => none
    for other in [other, near, renamed] do
      IO.println s!"order {e.lt other} {other.lt e} {e.quickLt other} {other.quickLt e} {e == other} {e.equal other} {e.eqv other}"
