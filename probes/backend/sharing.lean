import Lean.Util.ShareCommon

/-! Equal parts of a value become one object: by the program's tables, by persistent ones and by the runtime's own. -/

inductive Tree where
  | leaf (value : Nat) (small : UInt8) (long : UInt64)
  | node (left right : Tree) (name : String) (more : Array Nat)

def Tree.full : Nat → Nat → Tree
  | 0, seed => .leaf (2 ^ 70 + seed % 2) (seed % 2).toUInt8 7
  | depth + 1, seed => .node (full depth (2 * seed)) (full depth (2 * seed + 1)) s!"depth {depth}" #[depth, 2 ^ 80]

unsafe def Tree.places (tree : Tree) (found : List USize) : List USize :=
  let place := ptrAddrUnsafe tree
  let found := if found.contains place then found else place :: found
  match tree with
  | .leaf .. => found
  | .node left right .. => right.places (left.places found)

unsafe def main : IO Unit := do
  let tree := Tree.full 6 (← IO.getStdin >>= fun _ => pure 0)
  IO.println s!"{(tree.places []).length} apart"
  IO.println s!"{((Lean.ShareCommon.shareCommon tree).places []).length} by tables"
  IO.println s!"{((ShareCommon.shareCommon' tree).places []).length} by the runtime"
  let (first, second) := (do
    let first ← Lean.ShareCommon.PShareCommonT.withShareCommon tree
    let second ← Lean.ShareCommon.PShareCommonT.withShareCommon (Tree.full 6 0)
    return (first, second) : Lean.ShareCommon.PShareCommonM _).run
  IO.println s!"{(second.places (first.places [])).length} in two values, one object: {ptrEq first second}"
  let deep := (List.range 300000).map (· % 3)
  IO.println s!"{(Lean.ShareCommon.shareCommon deep).length} deep"
  let row := Array.replicate 200000 (some "text") ++ (Array.range 100000).map fun index => some s!"text {index % 5}"
  let shared := ShareCommon.shareCommon' row
  IO.println s!"{shared.size} {ptrEq shared[200000]! shared[200005]!} {ptrEq shared[200000]! shared[200001]!}"
