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
# with the reader's own, and with those that need a signature
take() { local name=$1 from=$2; shift 2; answer "$name" "$wean" --own-certificates "$work/$from.certificates" "$@"; }
takeSigned() { local name=$1 from=$2; shift 2; answer "$name" "$wean" --certificates "$work/$from" "$@"; }
signBenevolent() { bash "$TREE/scripts/certificates.sh" sign --benevolent "$@" >/dev/null || wrong "sign" "$*"; }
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
    has $name "$(take claim $name)" "exit 1"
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
# whose word counts, and that it is said (notes/benevolent-trust.md)
BENEVOLENT="signed with the benevolent key, which is public"
WEANS="signed by wean with its private key"
OWN="from the reader's own certificates, which nobody signed"
SIGNED_INDEX=$TREE/data/certificates/certificates-Init-Std-Lean-Lake.All-Batteries-Plausible-Qq-Cli-LeanSearchClient-Aesop-ImportGraph-ProofWidgets-1-of-1.index
refused() { # <case> <what is said> <why>
  has "$1" "$2" "$3"
  has "$1" "$2" "exit 1"
  lacks "$1" "$2" "proofs taken"
}
# a theorem with a certificate that has the benevolent signature: <name>
benevolentOne() {
  file "$1" <<<"theorem $1 (n : Nat) : n < n + 1 := by omega
#print axioms $1"
  write "$1" >/dev/null
  signBenevolent "$work/$1.certificates"
}
signedByWean() {
  local said
  [ -f "$SIGNED_INDEX.sig" ] || { wrong signedByWean "no signed index here: $SIGNED_INDEX"; return; }
  cp "$SIGNED_INDEX" "$work/library.index"; cp "$SIGNED_INDEX.sig" "$work/library.index.sig"
  file library <<<'theorem swap (p q : Prop) : p ∧ q ↔ q ∧ p := by exact ⟨fun h => ⟨h.2, h.1⟩, fun h => ⟨h.2, h.1⟩⟩
#print axioms swap'
  said=$(takeSigned library library.index)
  has library "$said" "1 proofs taken from certificates, 1 of them $WEANS"
  has library "$said" "._certificate.library.sha256_"
  has library "$said" ".wean]"
  # with both signatures it is wean's that is used and named
  signBenevolent "$work/library.index"
  said=$(takeSigned library library.index --benevolent)
  has library "$said" "1 of them $WEANS"
  lacks library "$said" benevolent
  # one byte more
  printf x >>"$work/library.index"
  refused library "$(takeSigned library library.index)" "does not hold"
}
signedBenevolent() {
  local said
  benevolentOne shared
  refused shared "$(takeSigned shared shared.certificates)" "--benevolent"
  refused shared "$(take shared shared)" "--benevolent"
  said=$(takeSigned shared shared.certificates --benevolent)
  has shared "$said" "1 proofs taken from certificates, 1 of them $BENEVOLENT"
  has shared "$said" ".benevolent]"
  has shared "$said" "propext]; $BENEVOLENT"
  has shared "$said" "exit 0"
  # the message with errors says it too
  echo 'example : 1 = 2 := by decide' >>"$work/shared.lean"
  has shared "$(takeSigned shared shared.certificates --benevolent)" "all are proven now. As taken: 1 of them $BENEVOLENT"
}
unsignedIsNotTaken() {
  file plain <<<'theorem plain (n : Nat) : n < n + 1 := by omega
#print axioms plain'
  write plain >/dev/null
  refused plain "$(takeSigned plain plain.certificates)" "--own-certificates"
  refused plain "$(takeSigned plain plain.certificates --benevolent)" "has no signature"
  has plain "$(take plain plain)" "1 of them $OWN"
  has plain "$(take plain plain)" ".unsigned]"
  # in a folder each file for itself
  mkdir "$work/mixed"
  cp "$work/plain.certificates" "$work/mixed/one.certificates"; cp "$work/plain.certificates" "$work/mixed/two.certificates"
  signBenevolent "$work/mixed/one.certificates"
  refused plain "$(takeSigned plain mixed --benevolent)" "two.certificates has no signature"
}
brokenSignature() {
  local signature switches
  file torn <<<'theorem torn (n : Nat) : n < n + 1 := by omega'
  write torn >/dev/null
  ssh-keygen -q -t ed25519 -N '' -f "$work/stranger"
  for signature in torn.certificates.sig torn.certificates.benevolent.sig; do
    ssh-keygen -Y sign -q -f "$work/stranger" -n wean-certificate <"$work/torn.certificates" >"$work/$signature"
    for switches in "" --benevolent; do
      refused torn "$(takeSigned torn torn.certificates $switches)" "$signature does not hold"
      refused torn "$(take torn torn $switches)" "$signature does not hold"
    done
    rm "$work/$signature"
  done
  # the benevolent key's in the place of wean's
  signBenevolent "$work/torn.certificates"
  cp "$work/torn.certificates.benevolent.sig" "$work/torn.certificates.sig"
  refused torn "$(takeSigned torn torn.certificates --benevolent)" "torn.certificates.sig does not hold"
}
nobodyToAsk() {
  local tool
  benevolentOne alone
  mkdir "$work/tools"
  for tool in dirname readlink; do ln -s "$(command -v $tool)" "$work/tools/$tool"; done
  refused alone "$(PATH=$work/tools takeSigned alone alone.certificates --benevolent)" "ssh-keygen"
}
# it is in the axiom's name, so whoever reads the module sees it
benevolentPassesOn() {
  local lean said
  benevolentOne Passed
  takeSigned Passed Passed.certificates --benevolent -R "$work" -o "$work/Passed.olean" >/dev/null
  file onward <<<'import Passed
theorem onward : 3 < 4 := Passed 3
#print axioms onward'
  for lean in "$wean" "$shipped"; do
    said=$(answer onward "$lean")
    has "onward by $lean" "$said" "Passed._certificate.Passed.sha256_"
    has "onward by $lean" "$said" ".benevolent]"
  done
  has onward "$(answer onward "$wean")" "$BENEVOLENT"
}
# the same statement on the word of two, in one file
signersStayApart() {
  local said
  benevolentOne first
  file second <<<'theorem second (n : Nat) : n < n + 2 := by omega'
  write second >/dev/null
  file apart <<<'theorem first (n : Nat) : n < n + 1 := by omega
theorem second (n : Nat) : n < n + 2 := by omega
theorem both : 1 < 2 ∧ 1 < 3 := ⟨first 1, second 1⟩
#print axioms both'
  said=$(take apart second --certificates "$work/first.certificates" --benevolent)
  has apart "$said" "2 proofs taken from certificates, "
  has apart "$said" "1 of them $BENEVOLENT"
  has apart "$said" "1 of them $OWN"
  has apart "$(tr '\n' ' ' <<<"$said")" ".benevolent,"
  has apart "$said" ".unsigned]"
}
# what rests on the benevolent key gets no record in which that is no longer said
benevolentDoesNotClimb() {
  benevolentOne ground
  file climbs <<<'theorem ground (n : Nat) : n < n + 1 := by omega
theorem climbs : 3 < 4 := by exact ground 3
theorem free : 1 + 1 = 2 := by decide'
  local said; said=$(takeSigned climbs ground.certificates --benevolent --write-certificates "$work/climbs.certificates")
  has climbs "$said" "no certificate of climbs: "
  has climbs "$said" "$BENEVOLENT"
  has climbs "$said" "1 certificates written"
  lacks climbs "$(cat "$work/climbs.certificates")" '"name":"climbs"'
}
signedFilesStayWhole() {
  benevolentOne whole
  local before; before=$(cat "$work/whole.certificates")
  has whole "$(write whole)" "exit 1"
  [ "$before" = "$(cat "$work/whole.certificates")" ] || wrong "whole: a signed file was changed" ""
}
lakePassesItOn() {
  benevolentOne Lakes
  mkdir "$work/package"; cp "$work/Lakes.lean" "$TREE/wean/lean-toolchain" "$work/package"
  printf 'name = "lakes"\n[[lean_lib]]\nname = "Lakes"\nmoreLeanArgs = ["--certificates", "%s", "--benevolent"]\n' "$work/Lakes.certificates" >"$work/package/lakefile.toml"
  has lake "$(cd "$work/package" && "$TREE/data/lean/wean/bin/lake" build Lakes 2>&1)" "1 of them $BENEVOLENT"
}
CASES=(secondRunSearchesNothing otherNamesAreTheSame changedDefinition axiomsByName unprovenIsNotWritten uncheckedIsNotWritten forgedShows reservedName
  otherAxiomsNeedLeave proofThatComputes proofThatRecurses helpersThatAreNamed equationsStayEquations sectionsAndEquations importShowsThem builtOnCertificates modules namesOfOtherModules unknownFormat
  signedByWean signedBenevolent unsignedIsNotTaken brokenSignature nobodyToAsk benevolentPassesOn signersStayApart benevolentDoesNotClimb signedFilesStayWhole lakePassesItOn)

[ $# -gt 0 ] || set -- "${CASES[@]}"
for case in "$@"; do "$case"; done
[ $failed = 0 ] && echo "$# right"
exit $failed
