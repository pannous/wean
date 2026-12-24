import Lean
/-! The steps a kernel takes for inductive types of several kinds: the least limit under which it adds a copy of each. -/
open Lean Meta

structure Single (α : Type) where
  one : α
inductive Plain where | a | b
inductive Rec where | zero | succ (n : Rec)
inductive Param (α : Type) where | nil | cons (head : α) (tail : Param α)
inductive Indexed : Nat → Type where | zero : Indexed 0 | succ (n : Nat) (before : Indexed n) : Indexed (n + 1)
inductive Prove (p : Prop) : Prop where | left (h : p) | right (h : p)
inductive NestList where | node (children : List NestList)
inductive NestListParam (α : Type) where | node (value : α) (children : List (NestListParam α))
inductive NestArray where | node (children : Array NestArray)
inductive NestPair where | leaf | node (both : NestPair × NestPair)
inductive NestDeep where | node (children : List (Nat × NestDeep))
inductive NestTwo where | node (children : List NestTwo) (more : Option NestTwo)

def least (isEnough : Nat → Bool) : Nat := Id.run do
  let mut (refused, accepted) := (0, 1000000)
  while refused + 1 < accepted do
    let middle := (refused + accepted) / 2
    if isEnough middle then accepted := middle else refused := middle
  return accepted

run_meta
  let env ← getEnv
  for name in [``Single, ``Plain, ``Rec, ``Param, ``Indexed, ``Prove, ``NestList, ``NestListParam, ``NestArray, ``NestPair, ``NestDeep, ``NestTwo] do
    let information ← getConstInfoInduct name
    let renamed : Expr → Option Expr
      | .const known levels => if known == name then some (.const `Copy levels) else none
      | _ => none
    let ctors ← information.ctors.mapM fun constructor => return { name := constructor.replacePrefix name `Copy, type := (← getConstInfo constructor).type.replace renamed }
    let copy : Declaration := .inductDecl information.levelParams information.numParams [{ name := `Copy, type := information.type, ctors }] false
    let adds (limit : Nat) : Bool := (Task.spawn fun _ => ((env : Environment).addDeclCore limit.toUSize 0 copy none).toOption.isSome).get
    IO.println s!"{name}: {least adds}"
