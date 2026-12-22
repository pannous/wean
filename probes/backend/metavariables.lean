import Lean.MetavarContext
/-! Metavariables replaced by their values, in contexts made at random: natively and as WebAssembly, the lines agree. -/
open Lean

abbrev Dice := StateM UInt64
def roll (sides : Nat) : Dice Nat := do
  let seed := (← get) * 6364136223846793005 + 1442695040888963407
  set seed
  return (seed >>> 33).toNat % sides

def free (i : Nat) : Expr := .fvar ⟨.num `x i⟩
def metaId (i : Nat) : MVarId := ⟨.num `m i⟩
def levelId (i : Nat) : LMVarId := ⟨.num `u i⟩

def level (metas : Nat) : Nat → Dice Level
  | 0 => do if (← roll 3) == 0 then return .zero else if (← roll 2) == 0 then return .param `v else
      return .mvar (levelId (← roll (metas + 1)))
  | depth + 1 => do match ← roll 5 with
    | 0 => return .succ (← level metas depth)
    | 1 => return .max (← level metas depth) (← level metas depth)
    | 2 => return .imax (← level metas depth) (← level metas depth)
    | _ => level metas 0

/-- A term over metavariables below `metas`, closed below `depth` binders. -/
def term (metas : Nat) : (size depth : Nat) → Dice Expr
  | 0, depth => do match ← roll 6 with
    | 0 => if depth > 0 then return .bvar (← roll depth) else return free 0
    | 1 | 2 => return free (← roll 4)
    | 3 => return .sort (← level metas 2)
    | 4 => return .const `c [← level metas 1]
    | _ => return .mvar (metaId (← roll (metas + 1)))
  | size + 1, depth => do
    let part := term metas size depth
    match ← roll 11 with
    | 0 => return .lam `y (← part) (← term metas size (depth + 1)) .default
    | 1 => return .forallE `y (← part) (← term metas size (depth + 1)) .implicit
    | 2 => return .letE `y (← part) (← part) (← term metas size (depth + 1)) false
    | 3 => return .mdata {} (← part)
    | 4 => return .proj `P 0 (← part)
    | 5 => let shared ← part; return .app (.app (.const `f []) shared) shared
    | 6 | 7 => return .app (← part) (← part)
    | _ =>
      let arguments ← (List.range (← roll 4)).mapM fun _ => part
      return mkAppN (.mvar (metaId (← roll (metas + 1)))) arguments.toArray

def metas : Nat := 14

/-- Each metavariable has a value over those before it, directly or delayed, or none. -/
def context : Dice MetavarContext := do
  let mut made : MetavarContext := {}
  for i in [0:metas] do
    if (← roll 4) != 0 then made := assignLevelMVarExp made (levelId i) (← if i == 0 then pure .zero else level (i - 1) 2)
    match ← roll 8 with
    | 0 => pure ()
    | 1 | 2 | 3 | 4 =>
      let pending : MVarId := ⟨.num `pending i⟩
      let count ← roll 3
      let delayed : DelayedMetavarAssignment := { fvars := (Array.range count).map free, mvarIdPending := pending }
      made := { made with dAssignment := made.dAssignment.insert (metaId i) delayed }
      if (← roll 6) != 0 then made := assignExp made pending (← if i == 0 then pure (.app (free 0) (free 1)) else term (i - 1) 2 0)
    | _ => made := assignExp made (metaId i) (← if i == 0 then pure (.const `z []) else term (i - 1) 2 0)
  return made

def main : IO Unit := do
  for seed in [1:400] do
    let ((made, terms), _) := (do
      let made ← context
      return (made, ← (List.range 3).mapM fun _ => term (metas - 1) 3 0) : Dice _).run seed.toUInt64
    for e in terms do
      let (after, filled) := instantiateExprMVarsImp made e
      IO.println s!"{seed} {filled.hash} {if filled.approxDepth < 9 then filled.dbgToString else ""}"
      for i in [0:metas] do
        for id in [metaId i, ⟨.num `pending i⟩] do
          if let some value := after.getExprAssignmentExp id then IO.println s!"  {id.name} {value.hash}"
        if let some value := getLevelMVarAssignmentExp after (levelId i) then IO.println s!"  {i} {value}"
      let l := Level.max (.mvar (levelId (metas - 1))) (.imax (.param `w) (.mvar (levelId (metas - 2))))
      IO.println s!"level {(instantiateLevelMVarsImp made l).2}"
