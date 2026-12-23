#!/usr/bin/env bash
# compare.sh tells each difference between two kernels apart: wean's part is played by a program that prints what the
# test wrote beside the file, Lean's by Lean. Run it with bash test/kernel/test_compare.sh
source "$(dirname "$0")/../native/checks.sh"
HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
work=$TREE/data/compare/test.$$
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT
file=$work/facts.ndjson
echo 'print read(arguments[1] + ".said")' >"$work/main.wap"

# an axiom A : Prop, a : A, bad : a (no type), and a name that holds the mark between name and reason
cat >"$file" <<'END'
{"meta":{"exporter":{"name":"lean4export","version":"3.1.0"},"format":{"version":"3.1.0"},"lean":{"githash":"","version":"4.34.1"}}}
{"in":1,"str":{"pre":0,"str":"A"}}
{"in":2,"str":{"pre":0,"str":"a"}}
{"in":3,"str":{"pre":0,"str":"bad"}}
{"in":4,"str":{"pre":0,"str":"x: y"}}
{"ie":0,"sort":0}
{"const":{"name":1,"us":[]},"ie":1}
{"const":{"name":2,"us":[]},"ie":2}
{"axiom":{"isUnsafe":false,"levelParams":[],"name":1,"type":0}}
{"axiom":{"isUnsafe":false,"levelParams":[],"name":2,"type":1}}
{"axiom":{"isUnsafe":false,"levelParams":[],"name":3,"type":2}}
{"axiom":{"isUnsafe":false,"levelParams":[],"name":4,"type":2}}
END
# compared <what wean says>: the counts of the summary, and the exit status
compared() {
	printf '%s\n' "$1" >"$file.said"
	WEAN_KERNEL=$work bash "$HERE/compare.sh" "$file" >"$work/summary"
	status=$?
	echo "$(grep -oE '^[a-zA-Z][a-zA-Z -]+(: wean accepts, Lean does not|, Lean accepts)?: [0-9]+' "$work/summary" | sed 's/.*: //; s/$/ /' | tr -d '\n')exit $status"
}
right=$'accepted A\naccepted a\nrefused bad: another reason'
odd='refused «x: y»: a reason'
check "the same verdicts with other reasons" "$(compared "$right"$'\n'"$odd")" "0 4 exit 0"
check "wean accepts what Lean refuses" "$(compared "${right/refused bad: another reason/accepted bad}"$'\n'"$odd")" "1 3 exit 1"
check "it is the first line" "$(head -n 1 "$work/summary")" "WORST: wean accepts, Lean does not: 1"
check "what differs from the file was accepted too" "$(compared "${right/refused bad/differs bad}"$'\n'"$odd")" "1 3 exit 1"
check "a name Lean's file does not declare" "$(compared "$right"$'\n'"$odd"$'\naccepted more')" "1 4 exit 1"
check "wean refuses what Lean accepts" "$(compared "${right/accepted a/refused a: x}"$'\n'"$odd")" "0 1 3 exit 3"
check "giving up is never alike" "$(compared "${right/refused bad/gave up bad}"$'\n'"$odd")" "0 1 3 exit 3"
check "a declaration without a verdict" "$(compared "$right")" "0 1 3 exit 3"
check "a file cut short" "$(compared $'accepted A\nunreadable: line 9')" "0 4 1 exit 3"
check "a line that is no verdict" "$(compared "$right"$'\n'"$odd"$'\nat main.wap:3')" "0 1 4 exit 3"
check "a warning beside the verdict" "$(compared "$right"$'\n'"$odd"$'\nwarning Nat.add: odd')" "0 4 exit 0"
echo 'fail "broken"' >"$work/main.wap"
check "a kernel that does not run" "$(compared '')" "0 1 4 0 exit 3"
printf 'eprint("the cause")\neprint("")\nfail "broken"\n' >"$work/main.wap"
compared '' >/dev/null
check "what it said before its last line is kept" "$(grep -c 'the cause' "$work/summary")" "1"
exit $((failures > 0))
