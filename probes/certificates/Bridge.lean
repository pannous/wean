import Lean
import Exported
/-! wap's integers are Lean's: each operation of the export beside Lean's own, so that Lean's tactics read them. -/
open Lean Meta Elab Tactic
/-- Opens the namespace that the export's constants stand in. -/
elab "open_exported" : command => do
  let env ← getEnv
  let some index := env.getModuleIdx? `Exported | throwError "no module Exported"
  let some sum := env.header.moduleData[index]!.constNames.find? (· matches .str _ "·sum") | throwError "the export has no integers"
  Command.elabCommand (← `(open $(mkIdent sum.getPrefix):ident))
open_exported
namespace Bridge
noncomputable def toInt (x : «int») : Int := «int».rec (fun n => (n : Int)) (fun n => Int.negSucc n) x
@[simp] theorem toInt_natural (n : Nat) : toInt (.«natural» n) = n := rfl
@[simp] theorem toInt_negative (n : Nat) : toInt (.«negative» n) = Int.negSucc n := rfl
theorem toInt_inj {x y : «int»} : x = y ↔ toInt x = toInt y := by
  constructor
  · intro h; rw [h]
  · cases x <;> cases y <;> simp <;> omega
theorem add_eq (a b : Nat) : «·add» a b = a + b := by induction b with | zero => rfl | succ n ih => exact congrArg Nat.succ ih
theorem predecessor_eq (a : Nat) : «·predecessor» a = a - 1 := by cases a <;> rfl
theorem subtract_eq (a b : Nat) : «·subtract» a b = a - b := by
  induction b with
  | zero => rfl
  | succ n ih => exact (congrArg «·predecessor» ih).trans (predecessor_eq _)
theorem multiply_eq (a b : Nat) : «·multiply» a b = a * b := by
  induction b with
  | zero => rfl
  | succ n ih => exact (congrArg (fun k => «·add» k a) ih).trans (add_eq _ _)
theorem counts_eq (a b : Nat) : toInt («·counts_subtracted» a b) = a - b := by
  have h : «·counts_subtracted» a b = Nat.rec (motive := fun _ => «int») (.«natural» («·subtract» a b)) (fun n _ => .«negative» n) («·subtract» b a) := rfl
  rw [h, subtract_eq, subtract_eq]
  cases e : b - a with
  | zero => exact (toInt_natural _).trans (by omega)
  | succ n => exact (toInt_negative _).trans (by omega)
theorem sum_eq (x y : «int») : toInt («·sum» x y) = toInt x + toInt y := by
  cases x <;> cases y
  · exact congrArg Int.ofNat (add_eq _ _)
  · exact (counts_eq _ _).trans (by simp; omega)
  · exact (counts_eq _ _).trans (by simp; omega)
  · exact (congrArg (fun n => Int.negSucc (n + 1)) (add_eq _ _)).trans (by simp; omega)
theorem minus_eq (x : «int») : toInt («·minus» x) = - toInt x := by
  cases x with
  | «natural» n => cases n <;> rfl
  | «negative» n => rfl
theorem times_eq (x y : «int») : toInt («·times» x y) = toInt x * toInt y := by
  have signed (n : Nat) : toInt (Nat.rec (motive := fun _ => «int») (.«natural» 0) (fun n _ => .«negative» n) n) = -(n : Int) := by cases n with | zero => rfl | succ n => rfl
  cases x <;> cases y
  · exact congrArg Int.ofNat (multiply_eq _ _)
  · exact (signed _).trans (by rw [multiply_eq]; simp [Int.negSucc_eq, Int.mul_neg])
  · exact (signed _).trans (by rw [multiply_eq]; simp [Int.negSucc_eq, Int.neg_mul])
  · exact (congrArg Int.ofNat (multiply_eq _ _)).trans (by simp [Int.negSucc_eq, Int.neg_mul_neg])
theorem not_above_eq (x y : «int») : («·not_above» x y = .«yes») ↔ toInt x ≤ toInt y := by
  have h : toInt («·subtracted» y x) = toInt y - toInt x := (sum_eq _ _).trans (by rw [minus_eq]; omega)
  have k (z : «int») : («int».rec (motive := fun _ => «bool») (fun _ => .«yes») (fun _ => .«no») z = .«yes») ↔ 0 ≤ toInt z := by cases z <;> simp <;> omega
  exact (k _).trans (by rw [h]; omega)

theorem below_eq (x y : «int») : («·below» x y = .«yes») ↔ toInt x < toInt y :=
  (not_above_eq _ _).trans (by rw [sum_eq]; exact Int.add_one_le_iff)
theorem count_equals_eq (a b : Nat) : («·equals» a b = .«yes») ↔ a = b := by
  induction a generalizing b with
  | zero => cases b with | zero => exact ⟨fun _ => rfl, fun _ => rfl⟩ | succ n => exact ⟨fun h => (nomatch (show «bool».«no» = .«yes» from h)), fun h => (nomatch h)⟩
  | succ m ih => cases b with | zero => exact ⟨fun h => (nomatch (show «bool».«no» = .«yes» from h)), fun h => (nomatch h)⟩ | succ n => exact (ih n).trans (by omega)
theorem equal_integers_eq (x y : «int») : («·equal_integers» x y = .«yes») ↔ toInt x = toInt y := by
  have parts (z : «int») : («·ups» z : Int) - «·downs» z = toInt z := by
    cases z with
    | «natural» n => exact Int.sub_zero _
    | «negative» n => exact (Int.zero_sub _).trans (Int.negSucc_eq n).symm
  refine (count_equals_eq _ _).trans ?_
  rw [add_eq, add_eq, ← parts x, ← parts y]
  omega
theorem negated_eq (b : «bool») : («·negated» b = .«yes») ↔ ¬ b = .«yes» := by
  cases b with
  | «no» => exact ⟨fun _ h => (nomatch h), fun _ => rfl⟩
  | «yes» => exact ⟨fun h => (nomatch (show «bool».«no» = .«yes» from h)), fun h => absurd rfl h⟩
theorem no_eq (b : «bool») : (b = .«no») ↔ ¬ b = .«yes» := by cases b <;> simp
theorem remainder_eq (a b : Nat) : «·remainder» a b = a % b ∧ «·divide» a b = a / b := by
  induction a with
  | zero => exact ⟨(Nat.zero_mod b).symm, (Nat.zero_div b).symm⟩
  | succ n ih =>
    have next : «·remainder» (n + 1) b = «bool».rec (motive := fun _ => Nat) («·remainder» n b + 1) 0 («·equals» («·remainder» n b + 1) b) := rfl
    have times : «·divide» (n + 1) b = «bool».rec (motive := fun _ => Nat) («·divide» n b) («·divide» n b + 1) («·equals» («·remainder» n b + 1) b) := rfl
    rw [next, times, ih.1, ih.2]
    cases e : «·equals» (n % b + 1) b with
    | «yes» =>
      have h := (count_equals_eq _ _).1 e
      have d : (n + 1) = b * (n / b + 1) := by rw [Nat.mul_add, Nat.mul_one]; have := Nat.div_add_mod n b; omega
      have p : 0 < b := by omega
      exact ⟨show 0 = (n + 1) % b by rw [d, Nat.mul_mod_right], show n / b + 1 = (n + 1) / b by rw [d, Nat.mul_div_cancel_left _ p]⟩
    | «no» =>
      have h : ¬ n % b + 1 = b := fun h => «bool».noConfusion (((count_equals_eq _ _).2 h).symm.trans e)
      rcases Nat.eq_zero_or_pos b with rfl | p
      · simp
      · have l := Nat.mod_lt n p
        have d := Nat.div_add_mod n b
        have := Nat.div_mod_unique p (a := n + 1) (c := n % b + 1) (d := n / b)
        have := this.2 ⟨by omega, by omega⟩
        exact ⟨this.2.symm, this.1.symm⟩
theorem minus_natural (n : Nat) : toInt («·minus» (.«natural» n)) = -(n : Int) := minus_eq _
theorem quotient_eq (x y : «int») : toInt («·truncated_quotient» x y) = (toInt x).tdiv (toInt y) := by
  cases x <;> cases y <;> rename_i a b
  · exact congrArg Int.ofNat (remainder_eq a b).2
  · exact (minus_natural («·divide» a (b + 1))).trans (congrArg (fun n : Nat => -(n : Int)) (remainder_eq a (b + 1)).2)
  · refine (minus_natural («·divide» (a + 1) b)).trans ((congrArg (fun n : Nat => -(n : Int)) (remainder_eq (a + 1) b).2).trans ?_)
    cases b <;> rfl
  · exact congrArg Int.ofNat (remainder_eq (a + 1) (b + 1)).2
theorem truncated_remainder_eq (x y : «int») : toInt («·truncated_remainder» x y) = (toInt x).tmod (toInt y) := by
  cases x <;> cases y <;> rename_i a b
  · exact congrArg Int.ofNat (remainder_eq a b).1
  · exact congrArg Int.ofNat (remainder_eq a (b + 1)).1
  · exact (minus_natural («·remainder» (a + 1) b)).trans (congrArg (fun n : Nat => -(n : Int)) (remainder_eq (a + 1) b).1)
  · exact (minus_natural («·remainder» (a + 1) (b + 1))).trans (congrArg (fun n : Nat => -(n : Int)) (remainder_eq (a + 1) (b + 1)).1)

/-- The operations that the lemmas above translate. Every other definition of the export is opened until one of them stands there. -/
def translated : List Name := [``«·sum», ``«·minus», ``«·times», ``«·not_above», ``«·below», ``«·equal_integers», ``«·equals», ``«·negated», ``«·truncated_quotient»,
  ``«·truncated_remainder», ``«·add», ``«·multiply», ``«·subtract», ``«·remainder», ``«·divide»]
def opened (e : Expr) : MetaM Expr := do
  let env ← getEnv
  let export? := env.getModuleIdxFor? ``«·sum»
  Meta.transform e (pre := fun t => do
    let .const name _ := t.getAppFn | return .continue
    if translated.contains name || env.getModuleIdxFor? name != export? then return .continue
    let some value ← unfoldDefinition? t | return .continue
    return .visit value.headBeta)
/-- What a value of a type with a condition says: its condition holds. -/
def addConditions (goal : MVarId) : MetaM MVarId := goal.withContext do
  let mut goal := goal
  for x in ← getLCtx do
    unless x.isImplementationDetail do
      let type ← opened (← instantiateMVars x.type)
      if type.isAppOf ``«·Subset» then
        let holds ← mkAppM ``«·Subset».«$3» #[x.toExpr]
        let (_, next) ← (← goal.assert (← mkFreshUserName `condition) (← inferType holds) holds).intro1P
        goal := next
  return goal
/-- The goal and the propositions known, in the operations that are translated. -/
def openAll (goal : MVarId) : MetaM MVarId := goal.withContext do
  let mut goal ← goal.change (← opened (← goal.getType)) (checkDefEq := false)
  -- from the last on: a changed one gives all behind it new names
  for x in (← getLCtx).decls.toList.reverse do
    let some x := x | continue
    if !x.isImplementationDetail && (← isProp x.type) then
      goal ← goal.changeLocalDecl x.fvarId (← opened (← instantiateMVars x.type)) (checkDefEq := false)
  return goal
elab "open_export" : tactic => liftMetaTactic fun goal => return [← openAll (← addConditions goal)]
/-- A statement of wap on integers and truth values as one on Lean's `Int`, for the tactics of Lean. -/
macro "translate_export" : tactic => `(tactic| (intros; open_export; try simp only [toInt_inj, not_above_eq, below_eq, equal_integers_eq, count_equals_eq, negated_eq, no_eq, sum_eq, minus_eq, times_eq, quotient_eq, truncated_remainder_eq,
    add_eq, multiply_eq, subtract_eq, (remainder_eq _ _).1, (remainder_eq _ _).2, toInt_natural, toInt_negative] at *))
/-- Each part of a statement by itself, so that the conditions of its variables are known where it is translated. -/
macro "part_export" : tactic => `(tactic| repeat' first | intro _ | with_reducible apply And.intro)
macro "prove_export" : tactic => `(tactic| (part_export <;> (translate_export; first | done | omega | grind | (simp_all; done))))
