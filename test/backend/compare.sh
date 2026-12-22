#!/usr/bin/env bash
# test/backend/compare.sh: Lean's own tests, run as WebAssembly by wean, against the output they expect.
#   compare.sh [--every <n>] [--results <rows>] [<file.lean>|<folder>…]   without files: lean/tests/compile and compile_bench
#   compare.sh --summary <rows   what the rows of earlier runs say together
# A file of lean/tests/elab or elab_fail is read by the command wean (scripts/wasm.sh wean), any other is made a program.
# A line for each program that is not alike, by its cause, then the counts. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
SECONDS_EACH=${SECONDS_EACH:-20}
# the Mac is shared: one at a time there, a machine of the cloud is all ours
case $(uname) in Darwin) AT_ONCE=${AT_ONCE:-1} ;; *) AT_ONCE=${AT_ONCE:-$(nproc)} ;; esac
STACK_KB=65520
# what lean/tests/elab/run_test.sh gives lean
READING=(--root=.. -DprintMessageEndPos=true -Dlinter.all=false -DElab.inServer=true)
reader=$TREE/data/lean/wean/bin/lean
# for the scripts of the tests, which call lean by its name
export PATH=${reader%/*}:$PATH
made=$TREE/data/lean/programs

isRead() { [[ $(basename "$(dirname "$1")") == elab* ]]; }
# what differs from one build to the next, as lean/tests/util.sh takes it out
normalize() {
	perl -pi -e 's/^measurement: (\S+) \S+( \S+)?$/measurement: $1 .../' "$1"
	! isRead "$2" || perl -pi -e 's/(\?(\w|_\w+))\.[0-9]+/$1/g; s#https://lean-lang\.org/doc/reference/(v?[0-9.]+(-rc[0-9]+)?|latest)#REFERENCE#g' "$1"
}
one() { # <file.lean>: its row: result, file, detail
	local file=$1 name out status expected exit_wanted
	name=$(basename "$file" .lean) out=$made/program_$name.out expected=$file.out.expected
	row() { printf '%s\t%s\t%s\n' "$1" "${file#"$TREE"/}" "$(tr '\t\n' '  ' <<<"$2" | cut -c1-200)"; }
	if [ -f "$file.no_compile" ] || [ -f "$file.no_compile_test" ] || [ -f "$file.no_test" ]; then row left-out "Lean does not compile it either"; return; fi
	TEST_ARGS=() TEST_LEAN_ARGS=() TEST_EXIT=0 TEST_BENCH=
	[[ $file != */elab_fail/* ]] || TEST_EXIT=nonzero
	cd "$(dirname "$file")" || return
	# shellcheck disable=SC1090
	[ -f "$file.init.sh" ] && source "$file.init.sh" 2>/dev/null
	local start=(bash "$TREE/scripts/wasm.sh" start "$file" "${TEST_ARGS[@]}")
	if isRead "$file"; then
		[ ! -f "$file.before.sh" ] || bash -- "$file.before.sh" >/dev/null 2>&1
		start=("$reader" "${READING[@]}" "${TEST_LEAN_ARGS[@]}" "$(basename "$file")")
		[[ $file == */elab_fail/* ]] || start=("${start[@]:0:1}" -Dcompiler.postponeCompile=false "${start[@]:1}")
	elif ! timeout 120 bash "$TREE/scripts/wasm.sh" make "$file" >"$out" 2>&1; then row not-made "$(head -n 3 "$out")"; return; fi
	ulimit -s $STACK_KB
	status=0
	timeout "$SECONDS_EACH" "${start[@]}" >"$out" 2>&1 || status=$?
	normalize "$out" "$file"
	[ -f "$expected" ] || expected=/dev/null
	exit_wanted=$status
	case $TEST_EXIT in nonzero) [ "$status" = 0 ] && exit_wanted=nonzero ;; *) exit_wanted=$TEST_EXIT ;; esac
	if [ "$status" = "$exit_wanted" ] && { [ -f "$file.out.ignored" ] || cmp -s "$expected" "$out"; }; then row alike ""
	# the host stops a program whose stack is full, in its own words
	elif [ "$TEST_EXIT" = nonzero ] && grep -q '^Stack overflow' "$expected" && grep -q 'call stack exhausted' "$out"; then row alike ""
	elif [ "$status" = 124 ]; then row too-slow "over $SECONDS_EACH s"
	elif grep -q '^nobody provides' "$out"; then row lacking "$(grep -m1 '^nobody provides' "$out")"
	elif grep -q 'wasm trap\|Error: failed' "$out"; then row stopped "$(grep -m3 'deadlock\|trap\|error\|!' "$out")"
	else row differs "exit $status: $(diff "$expected" "$out" | head -n 4)"; fi
}

if [ "${1:-}" = --one ]; then one "$2"; exit; fi
summary() { # <rows>
	grep -v '^alike\|^left-out' "$1"
	cut -f1 "$1" | sort | uniq -c
	! grep -qv '^alike\|^left-out' "$1"
}
every=1 rows=$made/rows.tsv
while :; do
	case ${1:-} in
	--every) every=$2; shift 2 ;;
	--results) rows=$2; shift 2 ;;
	--summary) sort >"$rows"; summary "$rows"; exit ;;
	*) break ;;
	esac
done
[ $# -gt 0 ] || set -- "$TREE"/lean/tests/compile "$TREE"/lean/tests/compile_bench
# a test may write programs of its own beside itself: _tmp_<name>.lean
files=$(for file in "$@"; do realpath "$file"; done | while IFS= read -r file; do
	if [ -d "$file" ]; then find "$file" -maxdepth 1 -name '*.lean' ! -name '_tmp_*' | sort; else echo "$file"; fi
done | awk -v every="$every" 'NR % every == 0')
# else the next lean of PATH would answer, and Lean be compared with itself
if grep -q '/elab[^/]*/[^/]*$' <<<"$files" && ! { [ -x "$reader" ] && [ -s "${reader%/*}/wean.cwasm" ]; }; then
	echo "compare.sh: there is no $reader: scripts/wasm.sh wean makes it" >&2
	exit 2
fi
bash "$TREE/scripts/wasm.sh" build || exit 1
xargs -P "$AT_ONCE" -I{} bash "$0" --one {} <<<"$files" | sort >"$rows"
summary "$rows"
