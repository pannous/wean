#!/usr/bin/env bash
# test/backend/compare.sh: Lean's own tests, run as WebAssembly by wean, against the output they expect.
#   compare.sh [--every <n>] [--results <rows>] [<file.lean>|<folder>…]   without files: lean/tests/compile and compile_bench
#   compare.sh --summary <rows   what the rows of earlier runs say together
# A file of lean/tests/elab, elab_fail or elab_bench is read by the command wean (scripts/wasm.sh wean); one of
# server_interactive is opened in wean's language server, which answers what the file asks; one of lean/src is a module of
# Lean's library, which wean compiles, and its files are compared with those of Lean's release; any other is made a program.
# A line for each program that is not alike, by its cause, then the counts. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
SECONDS_EACH=${SECONDS_EACH:-20}
# the Mac is shared: one at a time there, a machine of the cloud is all ours
case $(uname) in Darwin) AT_ONCE=${AT_ONCE:-1} ;; *) AT_ONCE=${AT_ONCE:-$(nproc)} ;; esac
STACK_KB=65520
# to make a program, which may hold all of Lean
MAKING_SECONDS=600
# for a module of the library
MODULE_SECONDS=1200
MODULE_PARTS=(olean olean.server olean.private ir.sig ir ilean)
LIBRARY=$TREE/lean/src
SHIPPED=$(dirname "$(dirname "$(readlink -f "$TREE/data/lean/wean/bin/cadical" 2>/dev/null)")")/lib/lean
# what the build of Lean's release gives lean (lean/src/{lakefile.toml.in,CMakeLists.txt}, lean/stage0/src/stdlib_flags.h)
COMPILING=(-Dlinter.coreInternal=true -Dinterpreter.prefer_native=false -Dinternal.parseQuotWithCurrentStage=true -Dpp.rawOnError=true)
# what lean/tests/elab/run_test.sh gives lean
READING=(--root=.. -DprintMessageEndPos=true -Dlinter.all=false -DElab.inServer=true)
# what lean/tests/server_interactive/run_test.sh gives lean before the file
SERVING=(-Dlinter.all=false --run run_test.lean)
reader=$TREE/data/lean/wean/bin/lean
# for the scripts of the tests, which call lean by its name
export PATH=${reader%/*}:$PATH
made=$TREE/data/lean/programs

isModule() { [[ $1 == "$LIBRARY"/* ]]; }
isRead() { [[ $(basename "$(dirname "$1")") == elab* ]]; }
isServed() { [[ $(basename "$(dirname "$1")") == server_interactive ]]; }
# what differs from one build to the next, as lean/tests/util.sh takes it out
normalize() {
	perl -pi -e 's/^measurement: (\S+) \S+( \S+)?$/measurement: $1 .../' "$1"
	! { isRead "$2" || isServed "$2"; } || perl -pi -e 's/(\?(\w|_\w+))\.[0-9]+/$1/g; s#https://lean-lang\.org/doc/reference/(v?[0-9.]+(-rc[0-9]+)?|latest)#REFERENCE#g' "$1"
}
row() { printf '%s\t%s\t%s\n' "$1" "${file#"$TREE"/}" "$(tr '\t\n' '  ' <<<"$2" | cut -c1-200)"; } # of $file
module() { # <file.lean>: the row of a module of Lean's library
	local file=$1 path at part status=0 unlike=
	path=${file#"$LIBRARY"/} path=${path%.lean}
	at=$made/library/${path//\//.}
	mkdir -p "$made/library"
	ulimit -s $STACK_KB
	timeout "$MODULE_SECONDS" "$reader" "${COMPILING[@]}" -R "$LIBRARY" -o "$at.olean" -i "$at.ilean" "$file" >"$at.out" 2>&1 || status=$?
	for part in "${MODULE_PARTS[@]}"; do
		[ ! -f "$SHIPPED/$path.$part" ] && [ ! -f "$at.$part" ] || cmp -s "$SHIPPED/$path.$part" "$at.$part" || unlike+=" $part"
	done
	if [ $status = 0 ] && [ -z "$unlike" ]; then row alike ""
	elif [ $status = 124 ]; then row too-slow "over $MODULE_SECONDS s"
	elif grep -q 'wasm trap\|Error: failed' "$at.out"; then row stopped "$(grep -m3 'trap\|!' "$at.out")"
	elif [ $status = 0 ] && [[ $unlike != *ilean* ]] && python3 "$TREE/test/backend/same_content.py" "$at" "$SHIPPED/$path"; then
		row same-content "bytes differ by what is shared or by the number of a macro's name:$unlike"
	else row differs "exit $status:$unlike $(head -n 3 "$at.out")"; fi
	# the library takes 2 GB
	rm -f "${MODULE_PARTS[@]/#/$at.}"
}
one() { # <file.lean>: its row: result, file, detail
	local file=$1 name out status=0 expected exit_wanted
	if isModule "$file"; then module "$file"; return; fi
	name=$(basename "$file" .lean) out=$made/program_$name.out expected=$file.out.expected
	if [ -f "$file.no_compile" ] || [ -f "$file.no_compile_test" ] || [ -f "$file.no_test" ]; then row left-out "Lean does not compile it either"; return; fi
	TEST_ARGS=() TEST_LEAN_ARGS=() TEST_EXIT=0 TEST_BENCH=
	[[ $file != */elab_fail/* ]] || TEST_EXIT=nonzero
	cd "$(dirname "$file")" || return
	# shellcheck disable=SC1090
	[ -f "$file.init.sh" ] && source "$file.init.sh" 2>/dev/null
	local start=(bash "$TREE/scripts/wasm.sh" start "$file" "${TEST_ARGS[@]}")
	[ ! -f "$file.before.sh" ] || bash -- "$file.before.sh" >/dev/null 2>&1
	if isRead "$file"; then
		start=("$reader" "${READING[@]}" "${TEST_LEAN_ARGS[@]}" "$(basename "$file")")
		[[ $file == */elab_fail/* ]] || start=("${start[@]:0:1}" -Dcompiler.postponeCompile=false "${start[@]:1}")
	elif isServed "$file"; then
		start=("$reader" "${SERVING[@]}" "$(basename "$file")")
	else
		timeout "$MAKING_SECONDS" bash "$TREE/scripts/wasm.sh" make "$file" >"$out" 2>&1 || status=$?
		# 124: it took too long, 137: the system had no memory left
		[ "$status" = 0 ] || { row not-made "exit $status of $MAKING_SECONDS s at most: $(head -n 3 "$out")"; return; }
	fi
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
	if [ -d "$file" ] && isModule "$file/"; then find "$file" -name '*.lean' | sort
	elif [ -d "$file" ]; then find "$file" -maxdepth 1 -name '*.lean' ! -name '_tmp_*' ! -name 'run_test.lean' | sort; else echo "$file"; fi
done | awk -v every="$every" 'NR % every == 0')
# else the next lean of PATH would answer, and Lean be compared with itself
if grep -q "/elab[^/]*/[^/]*\$\|/server_interactive/\|^$LIBRARY/" <<<"$files" && ! { [ -x "$reader" ] && [ -s "${reader%/*}/wean.cwasm" ]; }; then
	echo "compare.sh: there is no $reader: scripts/wasm.sh wean makes it" >&2
	exit 2
fi
bash "$TREE/scripts/wasm.sh" build || exit 1
xargs -P "$AT_ONCE" -I{} bash "$0" --one {} <<<"$files" | sort >"$rows"
summary "$rows"
