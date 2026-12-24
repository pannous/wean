#!/usr/bin/env bash
# test/backend/certificates.sh: what wean's lean answers with certificates and without (notes/certificates-in-lean.md).
#   certificates.sh [<case>…]   A line for each case that is not as it should be, with what was said. Exit: 0 all right, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
wean=$TREE/data/lean/wean/bin/wean
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$TREE/wean/lean-toolchain")/bin/lean
work=$TREE/data/lean/certificates
rm -rf "$work"; mkdir -p "$work"
export LEAN_PATH=$work

failed=0
wrong() { printf 'wrong: %s\n%s\n' "$1" "$2"; failed=1; }
has() { case $2 in *"$3"*) ;; *) wrong "$1: lacks «$3»" "$2" ;; esac; }
lacks() { case $2 in *"$3"*) wrong "$1: has «$3»" "$2" ;; esac; }
file() { cat >"$work/$1.lean"; }
# what is said on both channels, then the exit code
answer() { local name=$1; shift; (cd "$work" && "$@" "$name.lean" 2>&1; echo "exit $?"); }
write() { answer "$1" "$wean" --write-certificates "$work/$1.certificates"; }
take() { local name=$1 from=$2; shift 2; answer "$name" "$wean" --certificates "$work/$from.certificates" "$@"; }
# Lean's answer, wean's without the switches, and they are alike
asLean() { local theirs ours; theirs=$(answer "$1" "$shipped"); ours=$(answer "$1" "$wean"); [ "$theirs" = "$ours" ] || wrong "$1 without certificates" "$(diff <(echo "$theirs") <(echo "$ours"))"; }

secondRunSearchesNothing() {
  local said
  file fast <<<'import Lean.Elab.Tactic
theorem slow (a b : Nat) (h : a < b) : a + 1 ≤ b := by
  run_tac Lean.logInfo "searching"
  omega
#print axioms slow'
  asLean fast
  has fast "$(write fast)" "1 certificates written"
  said=$(take fast fast)
  lacks fast "$said" "searching"
  lacks fast "$(cat "$work/fast.certificates")" '"name":"wean"'
  has fast "$said" "1 proofs taken from certificates"
  has fast "$said" "'slow' depends on axioms: [slow._certificate.fast.sha256_"
  has fast "$said" "is taken from a certificate; checked by wean "
  has fast "$said" "its proof depends on axioms: [Quot.sound,"
  has fast "$(write fast)" "0 certificates written"
  has fast "$(cat "$work/fast.certificates")" "\"files\":[{\"name\":\"wean.cwasm\",\"sha256\":\"$(shasum -a 256 "$wean.cwasm" | cut -d' ' -f1)\"}]"
}
otherNamesAreTheSame() {
  file named <<<'def twice (n : Nat) := n + n
theorem even {m : Nat} : twice m = 2 * m := by unfold twice; omega
example (k : Nat) : twice k = 2 * k := by unfold twice; omega'
  file renamed <<<'def double (k : Nat) := k + k
theorem other (n : Nat) : double n = 2 * n := by unfold double; omega'
  write named >/dev/null
  has renamed "$(take renamed named)" "1 proofs taken"
}
changedDefinition() {
  file before <<<'def f (n : Nat) := n + 1
theorem one : f 1 = 2 := by decide'
  file after <<<'def f (n : Nat) := n + 2
theorem one : f 1 = 2 := by decide'
  write before >/dev/null
  has after "$(take after before)" "0 proofs taken"
  has after "$(take after before)" "exit 1"
}
axiomsByName() {
  file same <<<'axiom a : Nat
axiom b : Nat
theorem fine : a = a := by rfl'
  file different <<<'axiom a : Nat
axiom b : Nat
theorem no : a = b := by rfl'
  write same >/dev/null
  has same "$(take same same --allow-axiom a)" "1 proofs taken"
  has different "$(take different same --allow-axiom a --allow-axiom b)" "0 proofs taken"
  has different "$(take different same)" "exit 1"
}
unprovenIsNotWritten() {
  file open <<<'theorem gap : 2 + 2 = 5 := sorry
theorem onGap : 5 = 2 + 2 := gap.symm
theorem compiled : (10 : Nat) ∣ 100 := by native_decide'
  has open "$(write open)" "0 certificates written"
  file broken <<<'theorem fine : 1 + 1 = 2 := by decide
theorem wrong : 1 + 1 = 3 := by decide'
  has broken "$(write broken)" "no certificates written"
  [ ! -s "$work/broken.certificates" ] || wrong "broken: written" "$(cat "$work/broken.certificates")"
}
# what a file's own elaborators put into the environment, past the kernel
uncheckedIsNotWritten() {
  local name said
  file claim <<<'theorem falls : False := by trivial'
  file lieCore <<<'import Lean.Elab.Command
open Lean Elab Command
run_cmd
  let lie := Declaration.thmDecl { name := `lie, levelParams := [], type := mkConst `False, value := mkConst `True.intro }
  match (← getEnv).addDeclCore 0 0 lie none (doCheck := false) with
  | .ok env => setEnv env
  | .error _ => throwError "it is not there"
theorem fine : 1 + 1 = 2 := by decide'
  file lieOption <<<'import Lean.Elab.Command
open Lean Elab Command
run_cmd liftCoreM do
  let lie := Declaration.thmDecl { name := `lie, levelParams := [], type := mkConst `False, value := mkConst `True.intro }
  withOptions (debug.skipKernelTC.set · true) (addDecl lie)
theorem fine : 1 + 1 = 2 := by decide'
  file lieExample <<<'import Lean.Elab.Tactic
set_option debug.skipKernelTC true in
example : False := by run_tac do (← Lean.Elab.Tactic.getMainGoal).assign (Lean.mkConst `True.intro)
theorem fine : 1 + 1 = 2 := by decide'
  for name in lieCore lieOption lieExample; do
    said=$(write $name)
    has $name "$said" "exit 0"
    has $name "$said" "while replaying declaration"
    has $name "$(answer claim "$wean" --certificates "$work/$name.certificates" 2>&1)" "exit 1"
  done
  has lieExample "$(write lieExample; cat "$work/lieExample.certificates")" '"name":"fine"'
  file unchecked <<<'set_option debug.skipKernelTC true
theorem fine : 1 + 1 = 2 := by decide'
  has unchecked "$(write unchecked)" "1 certificates written"
}
forgedShows() {
  local statement
  file true <<<'theorem truth : 1 + 1 = 2 := by decide'
  file false <<<'theorem lie : 1 + 1 = 3 := by decide
#print axioms lie'
  write true >/dev/null
  # who claims to have checked it is named
  sed 's/"name":"wean [^"]*"/"name":"nobody"/' "$work/true.certificates" >"$work/forged.certificates"
  has false "$(take false forged)" "exit 1"
  printf '#print axioms truth\n' >>"$work/true.lean"
  has true "$(take true forged)" "checked by nobody"
  has true "$(take true forged)" "truth._certificate."
}
reservedName() {
  file reserved <<<'axiom x._certificate.y : False'
  has reserved "$(answer reserved "$wean")" "is reserved"
}
otherAxiomsNeedLeave() {
  file wish <<<'axiom wish : 1 = 2
theorem won : 2 = 1 := by exact wish.symm'
  write wish >/dev/null
  has wish "$(take wish wish)" "0 proofs taken"
  has wish "$(take wish wish --allow-axiom wish)" "1 proofs taken"
  file unwished <<<'theorem won : 2 = 1 := by exact wish.symm'
  has unwished "$(take unwished wish --allow-axiom wish)" "exit 1"
}
proofThatComputes() {
  file computes <<<'theorem both : True ∧ True := by constructor <;> trivial
example : And.rec (motive := fun _ => Nat) (fun _ _ => 5) both = 5 := by decide +kernel'
  asLean computes
  write computes >/dev/null
  # the theorem's alone: examples come last
  head -1 "$work/computes.certificates" >"$work/both.certificates"
  has computes "$(take computes both)" "all are proven now"
  has computes "$(take computes both)" "exit 0"
}
proofThatRecurses() {
  file recurses <<<'theorem least : Acc (fun a b : Nat => a < b) 0 := by exact .intro 0 fun y h => absurd h (Nat.not_lt_zero y)
example : Acc.rec (motive := fun _ _ => Nat) (fun _ _ _ => 5) least = 5 := by decide +kernel'
  asLean recurses
  write recurses >/dev/null
  head -1 "$work/recurses.certificates" >"$work/least.certificates"
  has recurses "$(take recurses least)" "1 proofs taken from certificates; all are proven now"
  has recurses "$(take recurses least)" "exit 0"
}
helpersThatAreNamed() {
  file helpers <<<'theorem outer (n : Nat) : n + 0 = n := by exact inner n
where inner (n : Nat) : n + 0 = n := by omega
#check outer.inner'
  write helpers >/dev/null
  has helpers "$(take helpers helpers)" "outer.inner"
  has helpers "$(take helpers helpers)" "exit 0"
}
equationsStayEquations() {
  file equation <<<'def g (n : Nat) := n + 1
@[simp] theorem g_eq (n : Nat) : g n = n + 1 := rfl
example (v : Fin (g 3)) : Fin 4 := by dsimp at v; exact v'
  asLean equation
  write equation >/dev/null
  has equation "$(take equation equation)" "exit 0"
  lacks equation "$(take equation equation)" "all are proven now"
}
sectionsAndEquations() {
  file section <<<'set_option linter.unusedSectionVars false
section
variable (α : Type u) [inst : DecidableEq α] (x y : α)
omit inst in
theorem all (h : x = y) : y = x := by exact h.symm
include inst in
theorem withInstance : x = x := by rfl
example (h : x = y) : y = x := by exact h.symm
end
theorem cases : (n : Nat) → n = 0 ∨ 0 < n
  | 0 => Or.inl rfl
  | n + 1 => Or.inr (Nat.succ_pos n)
theorem implicit : ∀ {n : Nat}, n < 3 → n < 4 := by intro n h; omega
#check @all
#check @withInstance
#check @cases
#check @implicit'
  asLean section
  write section >/dev/null
  local said; said=$(take section section)
  has section "$said" "5 proofs taken"
  [ "$(grep -v '^wean: ' <<<"$said")" = "$(answer section "$wean")" ] || wrong "section: says other things" "$said"
}
importShowsThem() {
  file Below <<<'theorem below (n : Nat) : n < n + 1 := by omega'
  file above <<<'import Below
theorem above : 3 < 4 := below 3
#print axioms above'
  write Below >/dev/null
  has Below "$(take Below Below -R "$work" -o "$work/Below.olean")" "1 proofs taken"
  has above "$(answer above "$wean")" "above' depends on axioms: [below._certificate.Below.sha256_"
  has above "$(answer above "$shipped")" "below._certificate.Below.sha256_"
  has above "$(answer above "$wean")" "nothing here vouches for"
  has above "$(take above Below)" "is taken from a certificate; checked by wean "
}
builtOnCertificates() {
  file lemma <<<'theorem lemma1 (n : Nat) : n < n + 1 := by omega'
  file onLemma <<<'theorem lemma1 (n : Nat) : n < n + 1 := by omega
theorem more : 3 < 4 := by exact lemma1 3'
  write lemma >/dev/null
  has onLemma "$(take onLemma lemma --write-certificates "$work/onLemma.certificates")" "1 certificates written"
  has onLemma "$(cat "$work/onLemma.certificates")" '"uses":["'
  has onLemma "$(cat "$work/onLemma.certificates")" 'propext'
}
modules() {
  file hidden <<<'module
import Init.Data.List.Lemmas
theorem reversed (l : List Nat) : l.reverse.length = l.length := by simp
public theorem open1 (n : Nat) : n ≤ n * n + n := by exact Nat.le_add_left n (n * n)
#print axioms reversed'
  asLean hidden
  has hidden "$(write hidden)" "2 certificates written"
  has hidden "$(take hidden hidden)" "2 proofs taken"
}
namesOfOtherModules() {
  file Shows <<<'module
public theorem shown (n : Nat) : n < n + 1 := by omega'
  file names <<<'module
import Shows
theorem again (k : Nat) : k < k + 1 := by omega
theorem _root_.Char.ofNat._proof_1 : 1 = 1 := by decide'
  (cd "$work" && "$wean" -R . -o Shows.olean Shows.lean)
  write Shows >/dev/null
  asLean names
  has names "$(take names Shows)" "1 proofs taken"
}
unknownFormat() {
  file format <<<'theorem truth : 1 + 1 = 2 := by decide'
  write format >/dev/null
  sed 's/"format":1/"format":2/' "$work/format.certificates" >"$work/later.certificates"
  has format "$(take format later)" "a record of format 2; this reads 1"
}
CASES=(secondRunSearchesNothing otherNamesAreTheSame changedDefinition axiomsByName unprovenIsNotWritten uncheckedIsNotWritten forgedShows reservedName
  otherAxiomsNeedLeave proofThatComputes proofThatRecurses helpersThatAreNamed equationsStayEquations sectionsAndEquations importShowsThem builtOnCertificates modules namesOfOtherModules unknownFormat)

[ $# -gt 0 ] || set -- "${CASES[@]}"
for case in "$@"; do "$case"; done
[ $failed = 0 ] && echo "$# right"
exit $failed
