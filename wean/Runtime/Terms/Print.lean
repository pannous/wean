import wean.Runtime.Terms.Replace

/-!
A term as plain text, for messages while debugging (`library/print.cpp`, `kernel/level.cpp`).
-/

namespace Runtime.Terms
open Lean

@[inline] def plain (name : Name) : String := name.toString (escape := false)

/-! ## Levels -/

def isNumber : Level → Bool
  | .zero => true
  | .succ level => isNumber level
  | _ => false

mutual
partial def levelText (level : Level) : String :=
  if isNumber level then toString level.depth else
  match level with
  | .param name => plain name
  | .mvar id => "?" ++ plain id.name
  | .succ level => "succ " ++ levelChild level
  | .max a b => "max " ++ levelChild a ++ levelRest level b
  | .imax a b => "imax " ++ levelChild a ++ levelRest level b
  | .zero => "0"

partial def levelChild (level : Level) : String :=
  if isNumber level || level.isParam || level.isMVar then levelText level else "(" ++ levelText level ++ ")"

/-- What follows the first operand: `max a (max b c)` is written `max a b c`. -/
partial def levelRest (whole right : Level) : String :=
  match whole, right with
  | .max .., .max a b | .imax .., .imax a b => " " ++ levelChild a ++ levelRest whole b
  | _, _ => " " ++ levelChild right
end

/-! ## Names of binders -/

def startsWithNumber (name : Name) : Bool := name.getRoot matches .num ..

/-- Whether a name would be mistaken for one in the term. -/
def isTaken (term : Expr) (name : Name) : Bool :=
  answerOf do
  let found ← findFrom true 0 (seen := ← Seen.new Unit) (term := term) (depth := 0) fun part _ =>
    match part with
    | .const other _ => if other.getRoot == name then .found else .done
    | .fvar other => if other.name == name then .found else .done
    | _ => .visit
  return found.isSome

partial def freeName (term : Expr) (name : Name) (tries : Nat := 0) : Name :=
  let candidate := if tries == 0 then name else name.appendIndexAfter tries
  if isTaken term candidate then freeName term name (tries + 1) else candidate

/-- The name shown for a binder, and its body with that name in the variable's place. -/
def opened (name : Name) (body : Expr) : Name × Expr :=
  let name := freeName body (if startsWithNumber name then `x else name)
  (name, answerOf <| putIn body 1 fun _ => .fvar ⟨name⟩)

/-- A metavariable's name does not begin with a number. -/
def metaName : Name → Name
  | .num .anonymous _ => `M
  | .str rest part => .str (metaName rest) part
  | .num rest part => .num (metaName rest) part
  | .anonymous => .anonymous

/-! ## Terms -/

partial def isAtomic : Expr → Bool
  | .const .. | .sort .. | .bvar .. | .lit .. | .mvar .. | .fvar .. => true
  | .proj _ _ body => isAtomic body
  | _ => false

def isArrow : Expr → Bool
  | .forallE _ _ body .default => !answerOf (hasVariable body 0)
  | _ => false

def bracketsOf : BinderInfo → String × String
  | .default => ("(", ")")
  | .implicit => ("{", "}")
  | .instImplicit => ("[", "]")
  | .strictImplicit => ("{{", "}}")

def quoted (text : String) : String := "\"" ++ text.replace "\"" "\\\"" ++ "\""

def optionText : Name × DataValue → String
  | (name, value) =>
    let value := match value with
      | .ofBool value => if value then "1" else "0"
      | .ofName value => plain value
      | .ofNat value => toString value
      | .ofString value => quoted value
      | _ => ""
    s!"{plain name}:{value} "

def sortText : Level → String
  | .zero => "Prop"
  | .succ .zero => "Type"
  | .succ level => "Type.{" ++ levelText level ++ "}"
  | level => "Sort.{" ++ levelText level ++ "}"

mutual
partial def termText (term : Expr) : String :=
  match term with
  | .mvar id => "?" ++ plain (metaName id.name)
  | .fvar id => plain id.name
  | .bvar index => s!"#{index}"
  | .lit (.natVal value) => toString value
  | .lit (.strVal value) => quoted value
  | .sort level => sortText level
  | .const name [] => plain name
  | .const name levels => plain name ++ ".{" ++ ", ".intercalate (levels.map levelText) ++ "}"
  | .mdata data body => "[mdata " ++ String.join (data.entries.map optionText) ++ termText body ++ "]"
  | .proj _ index body => s!"{childText body}.{index + 1}"
  | .app function argument =>
    (if function.isApp then termText function else childText function) ++ " " ++ childText argument
  | .letE name type value body nondep =>
    let (name, body) := opened name body
    s!"{if nondep then "have" else "let"} {plain name} : {termText type} := {termText value}; {termText body}"
  | .lam .. => "fun" ++ bindersText term
  | .forallE _ type body _ =>
    if !isArrow term then "forall" ++ bindersText term else
    let body := answerOf <| lowerFrom body 1 1
    childText type ++ " -> " ++ (if isArrow body then termText body else childText body)

partial def childText (term : Expr) : String :=
  if isAtomic term then termText term else "(" ++ termText term ++ ")"

/-- The binders of one kind from here on, and what they bind. -/
partial def bindersText (term : Expr) (isFunction : Bool := term.isLambda) : String :=
  let binder name type body info :=
    let (name, body) := opened name body
    let (left, right) := bracketsOf info
    s!" {left}{plain name} : {termText type}{right}" ++ bindersText body isFunction
  match term, isFunction with
  | .lam name type body info, true => binder name type body info
  | .forallE name type body info, false =>
    if isArrow term then ", " ++ termText term else binder name type body info
  | _, _ => (if isFunction then " => " else ", ") ++ termText term
end

@[export lean_expr_dbg_to_string]
def termToText (term : Address) : BaseIO String := return termText (← lent term)

end Runtime.Terms
