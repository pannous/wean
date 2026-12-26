#!/usr/bin/env bash
# test/backend/compare.sh: Lean's own tests, run as WebAssembly by wean, against the output they expect.
#   compare.sh [--wide] [--every <n>] [--results <rows>] [<file.lean>|<folder>…]   without files: lean/tests/compile and compile_bench;
#                                        with --wide by programs and a wean whose addresses have 64 bits
#   compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}   each folder with a script of its own, by wean's lake
#   compare.sh lean/tests/{docparse,misc,server} lean/doc/examples   each file by the script of its folder
#   compare.sh --list <file.lean>|<folder>…   only names the tests
#   compare.sh --summary <rows   what the rows of earlier runs say together
# A file of lean/tests/elab, elab_fail or elab_bench is read by the command wean (scripts/wasm.sh wean); one of
# server_interactive is opened in wean's language server, which answers what the file asks; one of lean/src is a module of
# Lean's library, which wean compiles, and its files are compared with those of Lean's release; any other is made a program.
# A line for each program that is not alike, by its cause, then the counts. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
SECONDS_EACH=${SECONDS_EACH:-20}
# the Mac is shared: one at a time there, a machine of the cloud is all ours
case $(uname) in Darwin) RUNNERS=${RUNNERS:-1} ;; *) RUNNERS=${RUNNERS:-$(nproc)} ;; esac
STACK_KB=65520
# to make a program, which may hold all of Lean
MAKING_SECONDS=600
# for a module of the library
MODULE_SECONDS=1200
# for a folder, whose script builds packages again and again
FOLDER_SECONDS=900
MODULE_PARTS=(olean olean.server olean.private ir.sig ir ilean)
LIBRARY=$TREE/lean/src
SHIPPED=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$TREE/wean/lean-toolchain")/lib/lean
# what the build of Lean's release gives lean (lean/src/{lakefile.toml.in,CMakeLists.txt}, lean/stage0/src/stdlib_flags.h)
COMPILING=(-Dlinter.coreInternal=true -Dinterpreter.prefer_native=false -Dinternal.parseQuotWithCurrentStage=true -Dpp.rawOnError=true)
# what lean/tests/elab/run_test.sh gives lean
READING=(--root=.. -DprintMessageEndPos=true -Dlinter.all=false -DElab.inServer=true)
# what lean/tests/server_interactive/run_test.sh gives lean before the file
SERVING=(-Dlinter.all=false --run run_test.lean)
# the programs and wean of each width have their place (scripts/wasm.sh)
WIDE=()
[ "${1:-}" != --wide ] || { WIDE=(--wide); shift; }
place=$TREE/data/lean${WIDE:+/wide}
reader=$place/wean/bin/lean
# for the scripts of the tests, which call lean by its name
export PATH=${reader%/*}:$PATH
made=$place/programs

SUITE=$TREE/lean
# a copy of the tests that have scripts, for they write where they stand
copy=$made/suite
COPIED=(tests/util.sh tests/pkg tests/lake tests/docparse tests/misc tests/misc_dir tests/server doc/examples)
# the folders whose script is called for each of their files, and these files
PILES='/(tests/docparse/[^/]*\.txt|tests/misc/[^/]*\.sh|tests/server/[^/]*\.lean|doc/examples/[^/]*\.lean)$'
isInPile() { [[ $1 =~ $PILES ]]; }
# the script of a folder of tests, by the first of these names
SCRIPTS=(run_test.sh test.sh)
# not run by Lean's suite either (lean/tests/CMakeLists.txt): what it calls flaky, needs elan or the net, or takes too long
UNTRIED='/pkg/(signal|test_extern|user_ext)$|/lake/.*(lake-packages|bootstrap|toolchain|online)'
# what wean says of C, which it refuses; a package with C of its own is counted apart
REFUSES_C='wean has no part in C'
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
	local file=$1 path at part status=0 unlike= root=$LIBRARY
	[[ $file != "$LIBRARY"/lake/* ]] || root=$LIBRARY/lake
	path=${file#"$root"/} path=${path%.lean}
	at=$made/library/${path//\//.}
	mkdir -p "$made/library"
	ulimit -s $STACK_KB
	timeout "$MODULE_SECONDS" "$reader" "${COMPILING[@]}" -R "$root" -o "$at.olean" -i "$at.ilean" "$file" >"$at.out" 2>&1 || status=$?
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
scriptOf() { # <folder>
	local script
	for script in "${SCRIPTS[@]}"; do [ ! -f "$1/$script" ] || { echo "$script"; return; }; done
	return 1
}
runScript() { # <folder in the copy> <folder of the commands lean and lake> [<file of the folder>]
	(
		cd "$1" || exit
		unset LEAN_PATH LEAN_SYSROOT
		export PATH=$2:$PATH STAGE=1 SRC_DIR=$SUITE/src TEST_DIR=$copy/tests BUILD_DIR=$copy SCRIPT_DIR=$SUITE/script LAKE=lake
		# shellcheck disable=SC2016
		timeout "$FOLDER_SECONDS" bash -c 'source "$TEST_DIR/util.sh"; script=$1; shift; source "./$script"' "$1" "$(scriptOf .)" "${@:3}"
	) </dev/null
}
byScript() { # <folder>|<file of a pile>: the row of a test that a script judges
	local file=$1 path=${1#"$SUITE"/} status=0 named=()
	local at=$copy/$path out=$copy/${path//\//.}.out
	[ -d "$file" ] || { named=("$(basename "$file")"); at=${at%/*}; }
	if [[ $file =~ $UNTRIED ]]; then row left-out "Lean's suite does not run it either"; return; fi
	runScript "$at" "${reader%/*}" "${named[@]}" >"$out" 2>&1 || status=$?
	if [ $status = 0 ]; then row alike ""
	elif [ $status = 124 ]; then row too-slow "over $FOLDER_SECONDS s"
	elif [ -d "$file" ] && [ -n "$(find "$file" -name '*.c' -o -name '*.cpp')" ]; then row with-c "$(grep -m1 "$REFUSES_C" "$out")"
	elif ! runScript "$at" "$SHIPPED/../../bin" "${named[@]}" >"$out.lean" 2>&1; then row left-out "fails here with Lean's own lake too: $(tail -n 1 "$out.lean")"
	else row differs "exit $status: $(grep -v '^$' "$out" | tail -n 3)"; fi
}
# files of several folders have the same name, and runners work side by side
nameByPath() {
	local path=${1#"$TREE"/}
	path=${path%.lean}
	echo "${path//\//-}"
}
one() { # <file.lean>: its row: result, file, detail
	local file=$1 name out status=0 expected exit_wanted
	if [ -d "$file" ] || isInPile "$file"; then byScript "$file"; return; fi
	if isModule "$file"; then module "$file"; return; fi
	name=$(nameByPath "$file") out=$made/program_$name.out expected=$file.out.expected
	if [ -f "$file.no_compile" ] || [ -f "$file.no_compile_test" ] || [ -f "$file.no_test" ]; then row left-out "Lean does not compile it either"; return; fi
	TEST_ARGS=() TEST_LEAN_ARGS=() TEST_EXIT=0 TEST_BENCH=
	[[ $file != */elab_fail/* ]] || TEST_EXIT=nonzero
	cd "$(dirname "$file")" || return
	# shellcheck disable=SC1090
	[ -f "$file.init.sh" ] && source "$file.init.sh" 2>/dev/null
	local start=(bash "$TREE/scripts/wasm.sh" start "${WIDE[@]}" --name "$name" "$file" "${TEST_ARGS[@]}")
	[ ! -f "$file.before.sh" ] || bash -- "$file.before.sh" >/dev/null 2>&1
	if isRead "$file"; then
		start=("$reader" "${READING[@]}" "${TEST_LEAN_ARGS[@]}" "$(basename "$file")")
		[[ $file == */elab_fail/* ]] || start=("${start[@]:0:1}" -Dcompiler.postponeCompile=false "${start[@]:1}")
	elif isServed "$file"; then
		start=("$reader" "${SERVING[@]}" "$(basename "$file")")
	else
		timeout "$MAKING_SECONDS" bash "$TREE/scripts/wasm.sh" make "${WIDE[@]}" --name "$name" "$file" >"$out" 2>&1 || status=$?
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
every=1 rows=$made/rows.tsv list=
while :; do
	case ${1:-} in
	--every) every=$2; shift 2 ;;
	--results) rows=$2; shift 2 ;;
	--list) list=yes; shift ;;
	--summary) sort >"$rows"; summary "$rows"; exit ;;
	*) break ;;
	esac
done
[ $# -gt 0 ] || set -- "$TREE"/lean/tests/compile "$TREE"/lean/tests/compile_bench
# a test may write programs of its own beside itself: _tmp_<name>.lean
files=$(for file in "$@"; do realpath "$file"; done | while IFS= read -r file; do
	if [ -d "$file" ] && isModule "$file/"; then find "$file" -name '*.lean' | sort
	elif [ -d "$file" ] && find "$file" -maxdepth 1 -type f | grep -qE "$PILES"; then
		find "$file" -maxdepth 1 -type f | grep -E "$PILES" | grep -v "/run_test\.[a-z]*\$" | sort
	elif [ -d "$file" ] && [ "$(find "$file" -maxdepth 1 -name '*.lean' | head -n 1)" = "" ]; then
		find "$file" -name "${SCRIPTS[0]}" -o -name "${SCRIPTS[1]}" | sed 's#/[^/]*$##' | sort
	elif [ -d "$file" ] && scriptOf "$file" >/dev/null && [[ $file == */pkg/* || $file == */lake/* || $file == */misc_dir/* || $file == */doc/examples/* ]]; then echo "$file"
	elif [ -d "$file" ]; then find "$file" -maxdepth 1 -name '*.lean' ! -name '_tmp_*' ! -name 'run_test.lean' | sort; else echo "$file"; fi
done | awk -v every="$every" 'NR % every == 0')
[ -z "$list" ] || { echo "$files"; exit; }
# else the next lean of PATH would answer, and Lean be compared with itself
if grep -q "/elab[^/]*/[^/]*\$\|/server_interactive/\|^$LIBRARY/" <<<"$files" && ! { [ -x "$reader" ] && [ -s "${reader%/*}/wean.cwasm" ]; }; then
	echo "compare.sh: there is no $reader: scripts/wasm.sh wean makes it" >&2
	exit 2
fi
bash "$TREE/scripts/wasm.sh" build "${WIDE[@]}" || exit 1
if grep -qv '\.lean$' <<<"$files" || grep -qE "$PILES" <<<"$files"; then
	[ -s "${reader%/*}/lake.cwasm" ] || { echo "compare.sh: there is no lake of wean: scripts/wasm.sh lake makes it" >&2; exit 2; }
	mkdir -p "$copy"
	(cd "$SUITE" && rsync -aR "${COPIED[@]}" "$copy/")
fi
xargs -P "$RUNNERS" -I{} bash "$0" "${WIDE[@]}" --one {} <<<"$files" | sort >"$rows"
summary "$rows"
