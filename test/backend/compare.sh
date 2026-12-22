#!/usr/bin/env bash
# test/backend/compare.sh: Lean programs, compiled to WebAssembly by wean, against the output Lean's own tests expect.
#   compare.sh [<file.lean>…]   without files: all of lean/tests/compile and compile_bench
# A line for each program that is not alike, by its cause, then the counts. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
SECONDS_EACH=${SECONDS_EACH:-20}
AT_ONCE=${AT_ONCE:-4}
STACK_KB=65520
made=$TREE/data/lean/programs

one() { # <file.lean>: its row: result, file, detail
	local file=$1 name out status expected exit_wanted
	name=$(basename "$file" .lean) out=$made/program_$name.out expected=$file.out.expected
	row() { printf '%s\t%s\t%s\n' "$1" "${file#"$TREE"/}" "$(tr '\t\n' '  ' <<<"$2" | cut -c1-200)"; }
	if [ -f "$file.no_compile" ] || [ -f "$file.no_compile_test" ] || [ -f "$file.no_test" ]; then row left-out "Lean does not compile it either"; return; fi
	TEST_ARGS=() TEST_EXIT=0
	cd "$(dirname "$file")" || return
	# shellcheck disable=SC1090
	[ -f "$file.init.sh" ] && source "$file.init.sh" 2>/dev/null
	if ! timeout 120 bash "$TREE/scripts/wasm.sh" make "$file" >"$out" 2>&1; then row not-made "$(head -n 3 "$out")"; return; fi
	ulimit -s $STACK_KB
	status=0
	timeout "$SECONDS_EACH" bash "$TREE/scripts/wasm.sh" start "$file" "${TEST_ARGS[@]}" >"$out" 2>&1 || status=$?
	sed -i '' -E 's/^measurement: ([^ ]+) .*$/measurement: \1 .../' "$out"
	[ -f "$expected" ] || expected=/dev/null
	exit_wanted=$status
	case $TEST_EXIT in nonzero) [ "$status" = 0 ] && exit_wanted=nonzero ;; *) exit_wanted=$TEST_EXIT ;; esac
	if [ "$status" = "$exit_wanted" ] && { [ -f "$file.out.ignored" ] || cmp -s "$expected" "$out"; }; then row alike ""
	# the host stops a program whose stack is full, in its own words
	elif [ "$TEST_EXIT" = nonzero ] && grep -q '^Stack overflow' "$expected" && grep -q 'call stack exhausted' "$out"; then row alike ""
	elif [ "$status" = 124 ]; then row too-slow "over $SECONDS_EACH s"
	elif grep -q '^nobody provides' "$out"; then row lacking "$(grep -m1 '^nobody provides' "$out")"
	elif grep -q 'wasm trap\|Error: failed' "$out"; then row stopped "$(grep -m3 'trap\|error\|!' "$out")"
	else row differs "exit $status: $(diff "$expected" "$out" | head -n 4)"; fi
}

if [ "${1:-}" = --one ]; then one "$2"; exit; fi
bash "$TREE/scripts/wasm.sh" build || exit 1
[ $# -gt 0 ] || set -- "$TREE"/lean/tests/compile/*.lean "$TREE"/lean/tests/compile_bench/*.lean
rows=$made/rows.tsv
# a test may write programs of its own beside itself: _tmp_<name>.lean
for file in "$@"; do realpath "$file"; done | grep -v '/_tmp_' | xargs -P "$AT_ONCE" -I{} bash "$0" --one {} | sort >"$rows"
grep -v '^alike\|^left-out' "$rows"
cut -f1 "$rows" | sort | uniq -c
! grep -qv '^alike\|^left-out' "$rows"
