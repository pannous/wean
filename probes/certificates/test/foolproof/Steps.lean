import Lean
/-! A theorem whose proof computes `succ` of `succ` of …, a hundred thousand within each other. Lean's kernel takes it. -/
open Lean
def more (a b : Nat) : Nat := Nat.rec a (fun _ r => Nat.succ r) b
run_cmd Elab.Command.liftCoreM do
  let bool := mkConst ``Bool
  let sum := mkApp2 (mkConst ``more) (mkNatLit 0) (mkNatLit 100000)
  let type := mkApp3 (mkConst ``Eq [1]) bool (mkApp2 (mkConst ``Nat.beq) sum (mkNatLit 100000)) (mkConst ``true)
  addDecl <| .thmDecl { name := `claimed, levelParams := [], type, value := mkApp2 (mkConst ``Eq.refl [1]) bool (mkConst ``true) }
