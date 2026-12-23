import Certificates.Fingerprint
/-! What a proof rests on: every axiom that can be reached from it and from its statement. -/
open Lean
namespace Certificates

/-- The constants that the kernel can come upon in a term: those named, the structures of its projections, and what its literals unfold to. -/
unsafe def reachedUnsafe (e : Expr) (found : NameSet) : NameSet := (visit e (mkPtrSet, found)).2
where
  visit (e : Expr) (state : PtrSet Expr × NameSet) : PtrSet Expr × NameSet :=
    let add (names : List Name) := (state.1, names.foldl .insert state.2)
    let into (parts : List Expr) (state : PtrSet Expr × NameSet) := parts.foldl (fun state part => visit part state) state
    match e with
    | .const c _ => add [c]
    | .lit (.natVal _) => add NUMBER_PARTS
    | .lit (.strVal _) => add TEXT_PARTS
    | .bvar _ | .sort _ | .fvar _ | .mvar _ => state
    | _ =>
      if state.1.contains e then state else
      let state := (state.1.insert e, state.2)
      match e with
      | .app f a => into [f, a] state
      | .lam _ t b _ | .forallE _ t b _ => into [t, b] state
      | .letE _ t v b _ => into [t, v, b] state
      | .mdata _ e => visit e state
      | .proj s _ e => into [e] (state.1, state.2.insert s)
      | _ => state
@[implemented_by reachedUnsafe] opaque reached (e : Expr) (found : NameSet) : NameSet

/-- The constants below a constant. Constructors and recursors stand for their type, whose block is taken as one: a recursor's
type names it, and its rules come from it. -/
def below (find : Name → Option ConstantInfo) (info : ConstantInfo) : Except String NameSet := do
  let ofAll (terms : List Expr) : NameSet := terms.foldl (fun found e => reached e found) {}
  match info with
  | .axiomInfo v => return ofAll [v.type]
  | .quotInfo v => return ofAll [v.type]
  | .defnInfo v => return ofAll [v.type, v.value]
  | .opaqueInfo v => return ofAll [v.type, v.value]
  | .thmInfo v => return ofAll [v.type, v.value]
  | .ctorInfo v => return ofAll [v.type]
  | .recInfo v => return ofAll [v.type]
  | .inductInfo v =>
    let mut types := []
    for type in v.all do
      let some (.inductInfo t) := find type | throw s!"{type} is no inductive type"
      types := t.type :: types
      for ctor in t.ctors do
        let some c := find ctor | throw s!"{ctor} is not known"
        types := c.type :: types
    return v.all.foldl (fun found type => Std.TreeSet.erase found type) (ofAll types)

/-- The axioms below each constant that was asked for, sorted by name, or why they are not known. -/
abbrev Rests := Std.HashMap Name (Except String (Array Name))
abbrev RestsM := ReaderT View (StateM Rests)

def joined (a b : Array Name) : Array Name := if b.all a.contains then a else ((a ++ b.filter (!a.contains ·)).qsort Name.quickLt)

/-- The axioms that a constant rests on, itself if it is one. What is needed and absent is refused: so is a literal where one of the
constants is missing that the kernel unfolds it to. -/
partial def axiomsOf (c : Name) : ExceptT String RestsM (Array Name) := ExceptT.mk do
  if let some known := (← getThe Rests)[c]? <|> (← read).knownAxioms c then return known
  modifyThe Rests (·.insert c (.error s!"{c} rests on itself"))
  let made ← (do
    let some info := (← read).find c | throw s!"{c} is not known"
    if info matches .axiomInfo _ && !(← read).declaredAs c matches some .axiom then throw s!"the body of {c} is hidden here"
    if info.isUnsafe || info.isPartial then throw s!"{c} is unsafe or partial"
    let mut all := if info matches .axiomInfo _ then #[c] else #[]
    match info with
    | .ctorInfo v => all ← axiomsOf v.induct
    | _ => for name in (← below (← read).find info) do unless name == c do all := joined all (← axiomsOf name)
    return all : ExceptT String RestsM (Array Name)).run
  modifyThe Rests (·.insert c made)
  return made
end Certificates
