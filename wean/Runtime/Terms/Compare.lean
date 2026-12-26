import wean.Runtime.Terms.Shared

/-!
Whether levels and terms are the same, and an order of them (`kernel/level.cpp`, `kernel/expr_eq_fn.cpp`,
`library/expr_lt.cpp`).
-/

namespace Runtime.Terms
open Lean

partial def sameLevels (a b : @& Level) : Bool :=
  if samePlace a b then true else
  if a.hash != b.hash then false else
  match a, b with
  | .zero, .zero => true
  | .param a, .param b => a == b
  | .mvar a, .mvar b => a == b
  | .succ a, .succ b => sameLevels a b
  | .max a a', .max b b' | .imax a a', .imax b b' => sameLevels a b && sameLevels a' b'
  | _, _ => false

@[export lean_level_eq]
def levelsEqual (a b : Address) : BaseIO Bool := return sameLevels (← lent a) (← lent b)

/-- Whether two terms are the same, with the names and kinds of their binders if `binders` says so. A pair of shared
parts that was compared before is not compared again: had it differed, all would be over. -/
partial def sameTerms (binders : Bool) (seen : @& Seen Unit) (a b : @& Expr) : BaseIO Bool := do
  if samePlace a b then return true
  if a.hash != b.hash then return false
  match a, b with
  | .bvar a, .bvar b => return a == b
  | .lit a, .lit b => return a == b
  | .mvar a, .mvar b => return a == b
  | .fvar a, .fvar b => return a == b
  | .sort a, .sort b => return a == b
  | .const a levels, .const b levels' => return a == b && levels == levels'
  | _, _ =>
  if isShared a && isShared b then
    if ← seen.wasHere (keyOf a (shortPlace (placeOf b))) then return true
  match a, b with
  | .mdata data a, .mdata data' b => sameTerms binders seen a b <&&> pure (data.entries == data'.entries)
  | .proj type index a, .proj type' index' b =>
    sameTerms binders seen a b <&&> pure (type == type' && index == index')
  | .app f a, .app g b => sameTerms binders seen a b <&&> sameTerms binders seen f g
  | .lam name type body info, .lam name' type' body' info'
  | .forallE name type body info, .forallE name' type' body' info' =>
    sameTerms binders seen type type' <&&> sameTerms binders seen body body' <&&>
      pure (!binders || name == name' && info == info')
  | .letE name type value body nondep, .letE name' type' value' body' nondep' =>
    sameTerms binders seen type type' <&&> sameTerms binders seen value value' <&&> sameTerms binders seen body body' <&&>
      pure (nondep == nondep' && (!binders || name == name'))
  | _, _ => return false

@[export lean_expr_eqv]
def termsEquivalent (a b : Address) : BaseIO Bool := do
  sameTerms false (← Seen.new Unit) (← lent a) (← lent b)

@[export lean_expr_equal]
def termsEqual (a b : Address) : BaseIO Bool := do
  sameTerms true (← Seen.new Unit) (← lent a) (← lent b)

/-! ## An order -/

/-- Names part by part from the front; a number comes before a text. -/
def nameParts : Name → List Name → List Name
  | .anonymous, parts => parts
  | name@(.str rest _), parts | name@(.num rest _), parts => nameParts rest (name :: parts)

def partsLess : List Name → List Name → Bool
  | [], parts => !parts.isEmpty
  | _, [] => false
  | a :: rest, b :: rest' =>
    match a, b with
    | .str _ a, .str _ b => a < b || a == b && partsLess rest rest'
    | .num _ a, .num _ b => a < b || a == b && partsLess rest rest'
    | a, _ => a matches .num ..

def nameLess (a b : Name) : Bool := partsLess (nameParts a []) (nameParts b [])

/-- By the first of two things that differ. -/
@[inline] def byFirst {α : Type} [BEq α] (a b : α) (less : α → α → Bool) (rest : Bool) : Bool :=
  if a == b then rest else less a b

partial def levelLess (byHash : Bool) (a b : Level) : Bool :=
  if samePlace a b then false else
  if a.depth != b.depth then a.depth < b.depth else
  if a.ctorIdx != b.ctorIdx then a.ctorIdx < b.ctorIdx else
  if byHash && a.hash != b.hash then a.hash < b.hash else
  match a, b with
  | .param a, .param b => nameLess a b
  | .mvar a, .mvar b => nameLess a.name b.name
  | .max a a', .max b b' | .imax a a', .imax b b' =>
    byFirst a b (levelLess byHash) (levelLess byHash a' b')
  | .succ a, .succ b => levelLess byHash a b
  | _, _ => false

def levelsLess (byHash : Bool) : List Level → List Level → Bool
  | [], levels => !levels.isEmpty
  | _, [] => false
  | a :: rest, b :: rest' => byFirst a b (levelLess byHash) (levelsLess byHash rest rest')

def valueLess : DataValue → DataValue → Bool
  | .ofString a, .ofString b => a < b
  | .ofNat a, .ofNat b => a < b
  | .ofBool a, .ofBool b => !a && b
  | .ofName a, .ofName b => nameLess a b
  | a, b => a.ctorIdx < b.ctorIdx

def optionsLess : List (Name × DataValue) → List (Name × DataValue) → Bool
  | [], options => !options.isEmpty
  | _, [] => false
  | a :: rest, b :: rest' =>
    let less a b := byFirst a.1 b.1 nameLess (valueLess a.2 b.2)
    less a b || !less b a && optionsLess rest rest'

partial def termLess (byHash : Bool) (a b : Expr) : Bool :=
  if samePlace a b then false else
  if a.ctorIdx != b.ctorIdx then a.ctorIdx < b.ctorIdx else
  if byHash && a.hash != b.hash then a.hash < b.hash else
  let less := termLess byHash
  match a, b with
  | .lit a, .lit b => a.lt b
  | .bvar a, .bvar b => a < b
  | .fvar a, .fvar b => nameLess a.name b.name
  | .mvar a, .mvar b => nameLess a.name b.name
  | .sort a, .sort b => levelLess byHash a b
  | .const a levels, .const b levels' => byFirst a b nameLess (levelsLess byHash levels levels')
  | .mdata data a, .mdata data' b => byFirst a b less (optionsLess data.entries data'.entries)
  | .proj type index a, .proj type' index' b => byFirst a b less (byFirst type type' nameLess (index < index'))
  | .app f a, .app g b => byFirst f g less (less a b)
  | .lam _ type body _, .lam _ type' body' _ | .forallE _ type body _, .forallE _ type' body' _ =>
    byFirst type type' less (less body body')
  | .letE _ type value body nondep, .letE _ type' value' body' nondep' =>
    if nondep != nondep' then !nondep else
    byFirst type type' less (byFirst value value' less (less body body'))
  | _, _ => false

@[export lean_expr_quick_lt]
def termQuickLess (a b : Address) : BaseIO Bool := return termLess true (← lent a) (← lent b)

@[export lean_expr_lt]
def termLessInFull (a b : Address) : BaseIO Bool := return termLess false (← lent a) (← lent b)

end Runtime.Terms
