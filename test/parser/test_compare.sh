#!/usr/bin/env bash
# compare.sh of the parsers tells each difference apart: wean's part is played by a program that prints what the test
# wrote, Lean's by Lean. Run it with bash test/parser/test_compare.sh
source "$(dirname "$0")/../native/checks.sh"
HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
work=$TREE/data/compare/parser-test.$$
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT
echo 'print read(args[0] + ".said")' >"$work/main.wap"

# compared <file> <what wean says>: the counts of the summary, and the exit status
compared() {
	printf '%s\n' "$2" >"$work/$1.said"
	WEAN_PARSER=$work bash "$HERE/compare.sh" "$work/$1" >"$work/summary"
	status=$?
	echo "$(grep -E '^[a-zA-Z]' "$work/summary" | sed -E 's/^(WORST|wean stops|failed|both stop|held up|the same|Lean could|alike)[^0-9]*([0-9]+).*/\1 \2,/' | tr '\n' ' ')exit $status"
}
# lean_reads <file>: Lean's own answer
lean_reads() { bash "$HERE/oracle.sh" build && bash "$HERE/oracle.sh" syntax "$work/$1"; }

# a grammar the file makes itself, used on the next line, one kind of it private to the file
printf '%s\n' 'local notation "⟪" x "⟫" => x' '/-- a "b" -/ def «a b» := ⟪1⟫' >"$work/good.lean"
right=$(lean_reads good.lean)
check "Lean's tree of what the file's own notation reads" "$(grep -c '(_private._stdin.0.«term⟪_⟫» "⟪" (num "1") "⟫")' <<<"$right")" 1
check "text and name as they stand" "$(grep -c '"/--" "a \\"b\\" -/".*`«a b»' <<<"$right")" 1
check "the same trees" "$(compared good.lean "$right")" "WORST 0, alike 1, exit 0"
check "another tree" "$(compared good.lean "${right/num/str}")" "WORST 1, alike 0, exit 1"
check "the cause, with the line it stands on" "$(grep -A 1 ' 1  num$' "$work/summary" | grep -c 'good.lean:2: .*⟪1⟫$')" 1
check "a tree of another form is no fault" "$(compared good.lean "${right/(null)/-}")" "WORST 0, the same 1, alike 1, exit 0"
check "what comes after it is compared" "$(compared good.lean "$(sed 's/(null)/-/; s/(num "1")/(str "1")/' <<<"$right")")" "WORST 1, the same 1, alike 0, exit 1"
check "wean stops where Lean goes on" "$(compared good.lean "$(head -n 2 <<<"$right")"$'\nerror 2:3: no notation')" "WORST 0, wean stops 1, alike 0, exit 3"
check "the reason with its count, then the line" "$(grep -A 1 ' 1  no notation' "$work/summary" | grep -c ':2:3: .*def')" 1
check "held up by an import, counted apart" "$(compared good.lean "$(head -n 1 <<<"$right")"$'\nerror 1:0: the import A.B is not read whole: a/A/B.lean:3:4: no notation')" "WORST 0, held up 1, alike 0, exit 3"
check "under the import that failed first" "$(grep -c ' 1  the import A.B is not read whole: a/A/B.lean:3:4: no notation' "$work/summary")" 1
check "a run that breaks off" "$(compared good.lean "$(head -n 2 <<<"$right")")" "WORST 0, failed 1, alike 0, exit 3"

printf '%s\n' 'def a := 1' 'def b := 1 +' 'def c := 2' >"$work/bad.lean"
wrong=$(lean_reads bad.lean)
check "Lean's first error ends its answer, placed after the last token read" "$(tail -n 1 <<<"$wrong")" "error 2:12: unexpected token 'def'; expected term"
check "the same error" "$(compared bad.lean "$wrong")" "WORST 0, alike 1, exit 0"
check "wean goes on where Lean stops" "$(compared bad.lean "$(sed '$d' <<<"$wrong")"$'\n(x)\nparsed 3 commands')" "WORST 1, alike 0, exit 1"
check "the same error in other words is no fault" "$(compared bad.lean "$(sed '$d' <<<"$wrong")"$'\nerror 2:12: x')" "WORST 0, the same 1, alike 1, exit 0"
check "another error at the same command" "$(compared bad.lean "$(sed '$d' <<<"$wrong")"$'\nerror 2:3: x')" "WORST 0, both stop 1, alike 0, exit 3"

echo 'import Nowhere' >"$work/alone.lean"
check "a file whose import is missing" "$(compared alone.lean 'parsed 0 commands')" "WORST 0, Lean could 1, alike 0, exit 2"
echo 'fail "broken"' >"$work/main.wap"
check "a parser that does not run" "$(compared good.lean '')" "WORST 0, failed 1, alike 0, exit 3"
exit $((failures > 0))
