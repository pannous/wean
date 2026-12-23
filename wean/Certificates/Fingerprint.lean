import Lean.Util.CollectLevelParams
import Lean.Environment

/-!
A stand-in with the interface that the elaborator needs; the encoding of notes/certificates.md is the library's module.
-/

namespace Certificates
open Lean

structure Known where
  /-- Of imported constants, whose meaning cannot change while a file is read. -/
  imported : Std.HashMap Name String := {}
  own : Std.HashMap Name String := {}
  deriving Inhabited

/-- Where constants are found, and which of them are imported. -/
structure View where
  find? : Name → Option ConstantInfo
  isImported : Name → Bool

abbrev FingerprintM := StateT Known (Except String)

private def digest (parts : List String) : String :=
  let text := String.join (parts.map fun part => s!"{part.utf8ByteSize}:{part}")
  let half (seed : UInt64) := (Nat.toDigits 16 (mixHash seed (hash text)).toNat |> String.ofList)
  half 7 ++ half 11

mutual
partial def ofExpr (view : View) (parameters : List Name) (expr : Expr) : FingerprintM String := do
  let mut done : Std.HashMap Expr String := {}
  let (text, _) ← (go expr).run done
  return text
where
  level (l : Level) : String := toString (l.instantiateParams parameters
    ((List.range parameters.length).map fun place => .param (.num .anonymous place)))
  go (e : Expr) : StateT (Std.HashMap Expr String) FingerprintM String := do
    if let some text := (← get)[e]? then return text
    let text ← match e with
      | .bvar place => pure (digest ["bvar", toString place])
      | .sort l => pure (digest ["sort", level l])
      | .const name levels => return digest ("const" :: (← ofConstant view name) :: levels.map level)
      | .app f a => return digest ["app", ← go f, ← go a]
      | .lam _ t b _ => return digest ["lam", ← go t, ← go b]
      | .forallE _ t b _ => return digest ["forall", ← go t, ← go b]
      | .letE _ t v b _ => return digest ["let", ← go t, ← go v, ← go b]
      | .lit (.natVal n) => return digest ["nat", toString n, ← ofConstant view ``Nat]
      | .lit (.strVal s) => return digest ["text", s, ← ofConstant view ``String]
      | .mdata _ b => return ← go b
      | .proj s i b => return digest ["proj", ← ofConstant view s, toString i, ← go b]
      | .fvar _ => throw "a free variable"
      | .mvar _ => throw "a hole"
    modify (·.insert e text)
    return text

partial def ofConstant (view : View) (name : Name) : FingerprintM String := do
  let known ← get
  if let some text := known.imported[name]? <|> known.own[name]? then return text
  let some info := view.find? name | throw s!"no constant {name}"
  if info.isUnsafe || info.isPartial then throw s!"{name} is unsafe or partial"
  let type ← match info with
    | .inductInfo _ | .ctorInfo _ | .recInfo _ => pure ""
    | _ => ofExpr view info.levelParams info.type
  let parameters := toString info.levelParams.length
  let text ← match info with
    | .defnInfo v => return ← keep (digest ["definition", parameters, type, ← ofExpr view v.levelParams v.value])
    | .thmInfo _ => pure (digest ["theorem", parameters, type])
    | .axiomInfo _ => pure (digest ["axiom", toString name, parameters, type])
    | .opaqueInfo v => pure (digest ["opaque", toString name, parameters, type, ← ofExpr view v.levelParams v.value])
    | .quotInfo _ => pure (digest ["quotient", toString name])
    | .inductInfo v => ofBlock v.all name
    | .ctorInfo v => return ← keep (digest ["constructor", toString name, ← ofConstant view v.induct])
    | .recInfo v => ofBlock v.all name
  keep text
where
  keep (text : String) : FingerprintM String := do
    modify fun known => if view.isImported name then { known with imported := known.imported.insert name text }
      else { known with own := known.own.insert name text }
    return text
  ofBlock (all : List Name) (name : Name) : FingerprintM String := do
    -- its own constants stand by name while the types of the block are read
    let before ← get
    let mut names := all
    for type in all do
      if let some (.inductInfo v) := view.find? type then names := names ++ v.ctors
    modify fun known => { known with own := names.foldl (fun own n => own.insert n (digest ["in the block", toString n])) known.own }
    let mut parts := []
    for member in names do
      if let some info := view.find? member then
        parts := (← ofExpr view info.levelParams info.type) :: toString member :: parts
    set before
    keep (digest ("inductive" :: toString name :: parts))
end

/-- Of a closed statement. Its universe parameters stand by their first appearance. -/
def fingerprint (view : View) (statement : Expr) : FingerprintM String :=
  return digest ["statement", ← ofExpr view (collectLevelParams {} statement).params.toList statement]

end Certificates
