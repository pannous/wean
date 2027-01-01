#!/usr/bin/env bash
# run.sh [--narrow] [<Lean's lean>]: certificates, by what they answer. Fingerprints are to be those of vectors.tsv, by wean and by Lean alike; the
# program is to certify what the kernel accepts, to refuse what it does not, and to find a statement under another name.
# With --narrow the program and wean have addresses of 32 bits. A line for each check; exit 0 if all hold.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd) sources=$(cd "$(dirname "$0")/.." && pwd)
. "$here/../../../test/backend/programs.sh"
wean=$bin
oracle=${1:-$shipped/lean}
# the program takes the library of the first lean in PATH
export PATH=${oracle%/*}:$PATH
work=$place/checker
# the program is built beside its sources, so each width has a folder with links to them
program=$work/program
certificates=$program/.lake/build/bin/certificates
failed=0

check() { # <what holds> <command>…
	local what=$1; shift
	if "$@" >"$work/said" 2>&1; then echo "✓ $what"; else echo "✗ $what"; head -n 12 "$work/said"; failed=1; fi
}
fails() { ! "$@"; }
says() { local expected=$1; shift; "$@"; grep -qF -- "$expected" "$work/said"; }
vectors() { "$@" "$here/statements.lean" | diff - "$here/vectors.tsv"; }
byLean() {
	local module
	mkdir -p "$work/oracle/Certificates"
	export LEAN_PATH=$work/oracle
	for module in Sha256 Fingerprint Axioms; do "$oracle" -R "$TREE/wean" -o "$work/oracle/Certificates/$module.olean" "$TREE/wean/Certificates/$module.lean" || return 1; done
	vectors "$oracle"
}
write() { "$certificates" write "$@" --checker test --runs "$wean/wean.cwasm" --runs "$certificates"; }
# a file of the checker becomes another one as soon as the first records are there
changed() { # <folder>
	local writer
	echo one >"$work/ran"
	"$certificates" write "$1" --checker test --runs "$work/ran" Init.Data.Nat.Lemmas &
	writer=$!
	while kill -0 "$writer" 2>/dev/null && [ -z "$(find "$1" -name '*.records' 2>/dev/null)" ]; do sleep 0.02; done
	echo two >"$work/ran"
	! wait "$writer"
}
PARTS=5
# modules with hidden bodies, `import all`, and some that do not import what the kernel knows by name and another of their part has
STACK=Init.Data.List.Lemmas
# but for the time that each module took
inParts() {
	local part
	write "$work/whole" $STACK || return 1
	for ((part = 1; part <= PARTS; part++)); do write "$work/parts" --part "$part/$PARTS" $STACK || return 1; done
	diff <(timeless "$work/whole") <(timeless "$work/parts")
}
timeless() { cat "$1"/*.records | sed 's/"milliseconds":[0-9]*//'; } # <folder>
named() { grep -qF "\"sha256\":\"$(shasum -a 256 "$1" | cut -d ' ' -f 1)\"" "$work/records/Init.Core.records"; }
# records that another program wrote are not taken for this one's
anew() { "$certificates" write "$work/anew" --checker test --runs "$work/ran" Init.Prelude && echo three >"$work/ran" && "$certificates" write "$work/anew" --checker test --runs "$work/ran" Init.Prelude && grep -qF "$(shasum -a 256 "$work/ran" | cut -d ' ' -f 1)" "$work/anew/Init.Prelude.records"; }
none() { [ -z "$(find "$1" -name '*.records')" ]; }
# the same records as another checker writes them
other() { # <folder> [<sed command>]
	mkdir -p "$1"
	for file in "$work/records"/*.records; do sed -e 's/"name":"test"/"name":"other"/g' ${2:+-e "$2"} "$file" >"$1/${file##*/}"; done
}
forge() { "$wean/lean" -R "$here" -o "$work/forged/forged.olean" "$here/forged.lean"; }

# one part of five modules, of which three that do not know of one another declare the same lemma
REPEATED=(Base One Two Three All)
repeated() { # <part>/<parts>
	local module folder=$work/repeated of=()
	rm -rf "$folder"
	mkdir -p "$folder"
	for module in "${REPEATED[@]}"; do LEAN_PATH=$folder "$wean/lean" -R "$here/repeated" -o "$folder/$module.olean" "$here/repeated/$module.lean" || return 1; of+=(--of "$module"); done
	LEAN_PATH=$folder write "$folder/records" "${of[@]}" --part "$1" All || return 1
	for module in One Two Three; do [ ! -f "$folder/records/$module.records" ] || grep -qF '"name":"pick.congr_simp"' "$folder/records/$module.records" || return 1; done
}

# two modules prove the same lemma, one of them with an axiom: what each builds on it rests on the proof of its own module
ALIKE=(Bare Resting)
alike() { # <module>…: in this order
	local module folder=$work/alike
	rm -rf "$folder"
	mkdir -p "$folder"
	for module in "${ALIKE[@]}"; do "$oracle" -R "$here/alike" -o "$folder/$module.olean" "$here/alike/$module.lean" || return 1; done
	LEAN_PATH=$folder write "$folder/records" --of Bare --of Resting "$@" || return 1
	[ "$(restingOn extra "$folder/records/Bare.records")" = "" ] && [ "$(restingOn extra "$folder/records/Resting.records")" = "fromResting same" ]
}
restingOn() { # <axiom> <records>: the theorems that name it
	python3 -I -c 'import json, sys
lines = open(sys.argv[2]).read().splitlines()[:-1]
print(*sorted(r["places"][0]["name"] for r in map(json.loads, lines) if sys.argv[1] in [a["name"] for a in r["axioms"]]))' "$@"
}

# a library that is used without its proofs
facts() { # <folder> [<sed command>]
	mkdir -p "$1"
	sed -e "${2:-}" "$here/bare/Facts.lean" >"$1/Facts.lean"
	"$oracle" -R "$1" -o "$1/Facts.olean" "$1/Facts.lean"
}
thinned() { LEAN_PATH=$work/facts write "$work/thin/records" Facts && "$certificates" index "$work/thin/index.index" "$work/thin/records"; }
without() { LEAN_PATH=$1 "$certificates" bare "$2" "${@:3}" --of Facts Facts; } # <library> <new folder> <option>…
# an extension whose name ends in a number
marked() { # says nothing beside its report
	local module
	mkdir -p "$work/marked"
	for module in Numbered Marked; do LEAN_PATH=$work/marked "$oracle" -R "$here/bare" -o "$work/marked/$module.olean" "$here/bare/$module.lean" || return; done
	! LEAN_PATH=$work/marked "$certificates" bare "$work/thin/marked" --own-certificates "$work/thin/index.index" --of Marked Marked 2>&1 | grep PANIC && test -e "$work/thin/marked/Marked.olean"
}
with() { LEAN_PATH=$work/thin/bare "$@" "$here/bare/Use.lean"; }

# a proof from someone who may lie, for a reader who states the theorem in Claim.lean
sealed() { # <folder> <source>: its proof as text
	local module; module=$(basename "$2" .lean)
	"$oracle" -R "$(dirname "$2")" -o "$1/$module.olean" "$2" && LEAN_PATH=$1 "$certificates" seal "$1/proof.ndjson" --theorem claimed "$module" &&
		LEAN_PATH=$1 "$certificates" seal "$1/small.ndjson" --theorem claimed --known Init "$module"
}
proves() { LEAN_PATH=$work/foolproof "$certificates" prove "$1" --theorem claimed "${@:2}" Claim; } # <file> [<option>…]
answers() { local expected=$1 status; shift; proves "$@"; status=$?; [ $status = "$expected" ] || { echo "status $status"; return 1; }; } # <status> <file> [<option>…]
REFUSED=1 UNDECIDED=3 DIVIDED=4
attack() { # <number> <sed command>: whole, and on the reader's own library
	mkdir -p "$work/foolproof/$1" && sed "$2" "$here/foolproof/Honest.lean" >"$work/foolproof/$1/Attack.lean" && sealed "$work/foolproof/$1" "$work/foolproof/$1/Attack.lean" &&
		answers $REFUSED "$work/foolproof/$1/proof.ndjson" && answers $REFUSED "$work/foolproof/$1/small.ndjson" --known Init
}
tampered() { python3 -I "$here/foolproof/tamper.py" "$1" "$work/foolproof/proof.ndjson" >"$work/foolproof/$1.ndjson" && answers $REFUSED "$work/foolproof/$1.ndjson"; }
# no line but the program's own says that anything is proven
silent() { local said; said=$("$@"); echo "$said"; ! grep -q '^proven' <<<"$said"; }
smaller() { [ $((100 * $(wc -c <"$work/foolproof/small.ndjson"))) -lt "$(wc -c <"$work/foolproof/proof.ndjson")" ]; }
# proofs with which no kernel comes to an end
endless() { # <theorem> <option>…
	[ -f "$work/foolproof/endless/Endless.olean" ] || { mkdir -p "$work/foolproof/endless" && "$oracle" -R "$here/foolproof" -o "$work/foolproof/endless/Endless.olean" "$here/foolproof/Endless.lean"; } || return
	LEAN_PATH=$work/foolproof/endless "$certificates" seal "$work/foolproof/$1.ndjson" --theorem "$1" --known Init Endless && answers $UNDECIDED "$work/foolproof/$1.ndjson" --proven-as "$1" --known Init "${@:2}"
}
# who asks is killed, and with them the judges have to go. Their folder is below one that no other process names
abandoned() {
	local asker folder=$work/foolproof/abandoned tries
	mkdir -p "$folder"
	(LEAN_PATH=$work/foolproof TMPDIR=$folder exec "$certificates" prove "$work/foolproof/runs.ndjson" --theorem claimed --proven-as runs --known Init "$@" Claim) >/dev/null 2>&1 &
	asker=$!
	for tries in {1..50}; do [ "$(pgrep -f "$folder/.* runs" | wc -l)" -ge 2 ] && break; sleep 0.1; done
	[ "$tries" -lt 50 ] || { echo "no judge has begun"; kill -KILL $asker; return 1; }
	sleep 1; kill -KILL $asker; wait $asker 2>/dev/null; sleep 2
	! pgrep -fl "$folder/.* runs"
}
# the axiom is in the reader's own module as well
shared() {
	mkdir -p "$work/foolproof/shared" && printf 'axiom trust_me : False\ntheorem claimed : 1 = 2 := trust_me.elim\n' >"$work/foolproof/shared/Shared.lean" && sealed "$work/foolproof/shared" "$work/foolproof/shared/Shared.lean" &&
		! LEAN_PATH=$work/foolproof/shared "$certificates" prove "$work/foolproof/shared/proof.ndjson" --theorem claimed Shared
}
# this program built by Lean, so with Lean's kernel
byLeansLake() {
	mkdir -p "$work/program-lean" && ln -sfn "$sources"/{Certificates,Certificates.lean,Main.lean,lakefile.toml,lean-toolchain} "$work/program-lean/" && (cd "$work/program-lean" && "${oracle%/*}/lake" build)
}

mkdir -p "$work/forged" "$program"
ln -sfn "$sources"/{Certificates,Certificates.lean,Main.lean,lakefile.toml,lean-toolchain} "$program/"
rm -rf "$work"/{records,whole,parts,part,alike,unlike,silent,bare,changed,anew,facts,other-facts,marked,thin,foolproof}
cd "$program" || exit 2
"$wean/lake" build >"$work/build" 2>&1 || { cat "$work/build"; exit 2; }
check "wean gives the statements their fingerprints" vectors "$wean/lake" env lean
check "Lean gives them the same" byLean
check "a library is checked and written" write "$work/records" Init.Core
check "its records name the kernel that ran by its sha256" named "$wean/wean.cwasm"
check "and the program" named "$certificates"
check "in parts, each checked with what it reaches of the others, it gets the same records" inParts
check "without such files nothing is checked" fails "$certificates" write "$work/changed" --checker test Init.Prelude
check "a checker that changes while it runs is refused" says "changed while it ran" changed "$work/changed"
check "and leaves no records" none "$work/changed"
check "records of another program are made anew" anew
check "an index is made of it" "$certificates" index "$work/index" "$work/records"
check "a theorem is found by its name" says "And.comm" "$certificates" find "$work/index" --import Init.Core --theorem And.comm
check "a statement is found by what it says" says "And.comm" "$certificates" find "$work/index" --import Init.Core "∀ {p q : Prop}, p ∧ q ↔ q ∧ p"
check "what nobody has proven is not found" says "not in this index" "$certificates" find "$work/index" --import Init.Core "∀ p : Prop, p"
check "text that is no statement is refused" fails "$certificates" find "$work/index" --import Init.Core "1 + 1"
check "records without those of their imports make no index" fails bash -c "mkdir -p '$work/part' && cp '$work/records/Init.Core.records' '$work/part' && '$certificates' index '$work/part.index' '$work/part'"
other "$work/alike"
other "$work/unlike" '/"name":"And.comm"/s/"axioms":\[\]/"axioms":[{"fingerprint":"0","name":"more"}]/'
other "$work/bare"
rm "$work/bare/Init.Core.records"
other "$work/silent" '/"name":"And.comm"/d'
check "two checkers at one make one record" says "0 differences" "$certificates" index "$work/both.index" "$work/records" "$work/alike"
check "it names them both" says "other, test" "$certificates" find "$work/both.index" --import Init.Core --theorem And.comm
check "an axiom that one of them does not name is told" fails "$certificates" compare "$work/records" "$work/unlike"
check "with the theorem" says "differs: And.comm of Init.Core" "$certificates" compare "$work/records" "$work/unlike"
check "a theorem that one of them left out is told" says "And.comm of Init.Core has no record of" "$certificates" compare "$work/records" "$work/silent"
check "and a module that one of them did not check" says "differs: Init.Core was not checked by [other]" "$certificates" compare "$work/records" "$work/bare"
check "a module with a false theorem is made" forge
check "it is refused by the kernel" says "while replaying declaration" env LEAN_PATH="$work/forged" "$certificates" write "$work/forged/records" --checker test --runs "$certificates" --of forged forged
check "and no file" fails test -e "$work/forged/records/forged.records"
for part in 1/5 3/5 1/2 1/1; do check "a lemma that three modules declare is proven for each, part $part" repeated $part; done
check "a lemma proven twice rests on what its own module says" alike Bare Resting
check "in the other order too" alike Resting Bare
check "a library with certificates is made" facts "$work/facts"
check "and checked" thinned
check "its proofs are replaced by their certificates" says "from the reader's own certificates, which nobody signed" without "$work/facts" "$work/thin/bare" --own-certificates "$work/thin/index.index"
check "a folder that is there is not written into" fails without "$work/facts" "$work/thin/bare" --own-certificates "$work/thin/index.index"
check "an extension whose name ends in a number is copied" marked
check "an index that nobody signed is refused" says "has no signature" without "$work/facts" "$work/thin/unsigned" --certificates "$work/thin/index.index"
for reader in "$oracle" "$wean/lean"; do
	check "${reader#"$HOME/"} computes with the proofs that stay" with "$reader"
	check "it names the certificates among the axioms" says "'used' depends on axioms: [_certificate.unsigned]" with "$reader"
	check "a proof that rests on another axiom stays" says "'byExtra' depends on axioms: [extra]" with "$reader"
	check "the others are gone" says "swapped._certificate.Facts.sha256_" with "$reader"
done
check "wean says what the name stands for" says "stands for certificates" with "$wean/lean"
check "another statement of the same name is made" facts "$work/other-facts" 's/: b ∨ a := Or.inl h.2/: a ∨ b := Or.inl h.1/'
check "it keeps its proof" says "2 because they have no certificate" without "$work/other-facts" "$work/thin/other" --own-certificates "$work/thin/index.index"
mkdir -p "$work/foolproof/unchecked"
"$oracle" -R "$here/foolproof" -o "$work/foolproof/Claim.olean" "$here/foolproof/Claim.lean" >/dev/null || failed=1
check "a theorem is written with its proof" sealed "$work/foolproof" "$here/foolproof/Honest.lean"
check "it proves what the reader states" says "proven: claimed, checked here by the kernel" proves "$work/foolproof/proof.ndjson"
check "a module that no kernel has checked is written too" sealed "$work/foolproof/unchecked" "$here/foolproof/Unchecked.lean"
check "it proves nothing" says "the kernel refuses claimed" proves "$work/foolproof/unchecked/proof.ndjson"
number=0
while IFS=$'\t' read -r name said change; do
	number=$((number + 1))
	check "refused: $name" says "$said" attack $number "$change" </dev/null
done <"$here/foolproof/attacks.tsv"
check "refused: an axiom that the reader has too" says "rests on the axiom trust_me" shared
check "on the reader's own library the file is a hundredth" smaller
check "and proves the same" says "proven: claimed, checked here by the kernel" proves "$work/foolproof/small.ndjson" --known Init
check "but not without the reader's word" says "leaves out what Init has" answers $UNDECIDED "$work/foolproof/small.ndjson"
check "a proof that runs for ever is stopped, and is not refused" says "undecided: stopped after 5 s" endless runs --seconds 5
check "one that fills the memory too" says "undecided: stopped at 1500 MB" endless fills --megabytes 1500
check "a file larger than the memory is not read" says "undecided: the file is larger" answers $UNDECIDED "$work/foolproof/proof.ndjson" --megabytes 5
check "the program is built with Lean's kernel" byLeansLake
both=(--kernel "$work/program-lean/.lake/build/bin/certificates")
check "both kernels are asked by one command" says "all 2 agree: proven" proves "$work/foolproof/proof.ndjson" "${both[@]}"
check "on the reader's own library too" says "all 2 agree: proven" proves "$work/foolproof/small.ndjson" --known Init "${both[@]}"
check "both refuse what is false" answers $REFUSED "$work/foolproof/unchecked/proof.ndjson" "${both[@]}"
check "a checker that says yes is counted" says "all 2 agree: proven" proves "$work/foolproof/proof.ndjson" --also true
check "a judge without an answer decides nothing" says "undecided: the kernel ended with status 0 and no answer" answers $UNDECIDED "$work/foolproof/proof.ndjson" --kernel "$(command -v true)"
check "the judges end when who asked is killed" abandoned "${both[@]}"
check "one that says no is told aloud" says "THE CHECKERS DISAGREE" answers $DIVIDED "$work/foolproof/proof.ndjson" --also false
check "one that is not there decides nothing" says "undecided: it did not start" answers $UNDECIDED "$work/foolproof/proof.ndjson" --also "$work/nowhere"
check "a name that speaks for the program is shown as a name" silent tampered false_voice
for name in $(python3 -I "$here/foolproof/tamper.py" 2>&1); do check "refused: a file with $name" tampered "$name"; done

# the kernel alone, a small program without Lean's library, which compares two texts (notes/foolproof-certificates.md "The judge that counts")
stated() { LEAN_PATH=$work/foolproof "$certificates" state "$work/foolproof/statement.ndjson" --theorem claimed "$@" Claim; } # [<option>…]
# what one takes, on every machine: what the honest proof needs, and some more
STEPS=200000000000 PAGES=49152
judged() { # <status> --proves|--proves-all <statement.ndjson> <proof.ndjson>
	local status
	"$place/programs/kernel-counted" $STEPS $PAGES "${@:2}"; status=$?
	[ $status = "$1" ] || { echo "status $status"; return 1; }
}
alone() { judged "$1" --proves "$work/foolproof/statement.ndjson" "$2"; } # <status> <proof.ndjson>
# operands within operands, by `Nat.succ` or by another operation
nested() { # <folder> [<sed command>]
	mkdir -p "$1" && sed "${2:-}" "$here/foolproof/Steps.lean" >"$1/Steps.lean" && sealed "$1" "$1/Steps.lean" && judged 0 --proves "$1/proof.ndjson" "$1/proof.ndjson"
}
# a file of several laws: the last one alone, and all of them
laws() { # <folder> [<sed command>]: without the last line, which joins the two
	mkdir -p "$1" && sed "${2:-}" "$here/foolproof/Laws.lean" >"$1/Laws.lean" && sealed "$1" "$1/Laws.lean" && sed '$d' "$1/proof.ndjson" >"$1/laws.ndjson"
}
steps() { alone 0 "$work/foolproof/proof.ndjson" 2>&1 | grep ' steps$'; }
sameSteps() { local once; once=$(steps) && echo "$once" && [ "$once" = "$(steps)" ]; }
check "the kernel alone is made, and counts" "$TREE/scripts/wasm.sh" "${NARROW[@]}" kernel --counted
check "a theorem is stated without a proof" stated
check "the kernel alone says that it is proven" says "proven: claimed" alone 0 "$work/foolproof/proof.ndjson"
check "twice in the same number of steps" sameSteps
check "a statement proves nothing" alone $REFUSED "$work/foolproof/statement.ndjson"
check "a file that leaves something out proves nothing" alone $REFUSED "$work/foolproof/small.ndjson"
check "nor does what no kernel has checked" alone $REFUSED "$work/foolproof/unchecked/proof.ndjson"
number=0
while IFS=$'\t' read -r name _; do
	number=$((number + 1))
	check "refused by it: $name" alone $REFUSED "$work/foolproof/$number/proof.ndjson"
done <"$here/foolproof/attacks.tsv"
for name in $(python3 -I "$here/foolproof/tamper.py" 2>&1); do check "refused by it: a file with $name" alone $REFUSED "$work/foolproof/$name.ndjson"; done
check "two laws in a file" laws "$work/foolproof/laws" 's/:= trusted/:= rfl/'
check "two laws in a file, one of them not proven" laws "$work/foolproof/unproven"
honest=$work/foolproof/laws/laws.ndjson unproven=$work/foolproof/unproven/laws.ndjson
check "both laws are proven" says "proven: first, second, resting on []" judged 0 --proves-all "$honest" "$honest"
check "the last one is, whatever the first rests on" says "proven: second" judged 0 --proves "$honest" "$unproven"
check "but not both" says "it rests on the axiom trusted" judged $REFUSED --proves-all "$honest" "$unproven"
check "nor by a proof of other laws" judged $REFUSED --proves-all "$honest" "$work/foolproof/proof.ndjson"
check "operands a hundred thousand within each other are computed" nested "$work/foolproof/nested"
check "of other operations too" nested "$work/foolproof/added" 's/Nat.succ r/Nat.add r 1/'
exit $failed
