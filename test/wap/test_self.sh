#!/usr/bin/env bash
# The self-build: the compiler wap makes of itself compiles programs, is a fixed point, and is as fast as main.
# Each of wap's own files is checked by that build, which refuses a file using a word of a file it does not use.
# Source: warp-lead's self-build plan, 2026-11-18. Run it with bash test/wap/test_self.sh; its modules run on the native wap on PATH
source "$(dirname "$0")/compile.sh"
root="$(cd -P "$(dirname "$0")/../.." && pwd -P)"
# how many CPU seconds wap1 may take to compile wap's compiler
SELF_COMPILE_SECONDS=120
# the instructions wap1 retires compiling wap's compiler, main's as measured (notes/OLD/speed.md), and how many percent
# more a change may take: lower the ceiling when a landing measures less, raise it only with the change's OK
SELF_COMPILE_INSTRUCTIONS=610000000000
SLOWER_PERCENT=1
# the machine's load from which the count is only printed: a busy machine adds up to 6.5% to it, so the ceiling is
# compared on a quiet machine, at night, and a count read under load gates and blames nothing
BUSY_LOAD=2
# the system time's options: seconds as `user` and `sys` lines, and on macOS (-l) the instructions retired too
[ "$(uname)" = Darwin ] && TIME_OPTIONS=-lp || TIME_OPTIONS=-p
# the mark of a line run.sh counts as skipped
SKIPPED="⊘"

# the module wap makes of its own compiler, wap1, compiles programs, and they run; wap1's build of the
# compiler, wap2, is the same bytes, a fixed point; both are built once, their types beside them (compile.sh
# compiler_built)
wap2=$(compiler_built "$stage/self" 2)
wap1=${wap2%2.wasm}1.wasm
# wap1 built, or why not
wap1_built() { [ -f "$wap1" ] || { echo "$wap2"; return 1; }; }
# what a program compiled by wap1 prints, or the error of either
self_built_ran() {
	wap1_built || return
	printf '%s\n' "$2" >"$stage/$1.wap"
	$wap "$wap1" "$stage/$1.wap" "$stage/$1.wasm" 2>&1 && $wap "$stage/$1.wasm" 2>&1
}
check "the compiler wap makes of itself compiles a program that runs" "$(self_built_ran hello 'print "hello from wap"')" "hello from wap"
check "wap built by itself is a fixed point: wap2 is wap1's bytes" "$(wap1_built && { cmp -s "$wap1" "$wap2" && echo same || echo differs; })" "same"
# wap1 compiling wap's compiler once, measured by the system's time, each stage's cost beside it (wap/core/stage.wap
# costed), in any job slot: a measure holds up no other run
measured="$stage/self/measured.txt"
self_compiled() {
	wap1_built || return
	"$tree/scripts/job-slot.sh" /usr/bin/time $TIME_OPTIONS $wap "${WAP_COMPILE_HEAP[@]}" "$wap1" "$source_compiler" "$stage/self/compiled.wasm" --stage-costs >"$stage/self/compiled.txt" 2>"$measured" || { cat "$stage/self/compiled.txt" "$measured"; return 1; }
}
# compared <check> <got> <expected> <measure>: a measure is compared where the machine is quiet; read under load it is
# a skipped line, neither green nor red
compared() {
	local load=$(uptime | sed 's/.*load averages*: *//; s/[.,].*//')
	[ "$load" -lt $BUSY_LOAD ] && check "$1" "$2" "$3" || echo "$SKIPPED busy (load $load): $4, not compared with main's"
}
failed=$(self_compiled) || { check "wap1 compiles wap's compiler" "$failed" "compiled"; exit 1; }
# its CPU seconds, under two minutes
seconds=$(awk '$1 == "user" || $1 == "sys" { cpu += $2 } END { printf "%d", cpu }' "$measured")
compared "wap1 compiles wap's compiler in under two minutes" "$([ $seconds -lt $SELF_COMPILE_SECONDS ] && echo "under two minutes" || echo "$seconds s CPU")" "under two minutes" "$seconds s CPU"
# the instructions it retires, at most main's and the slack (a machine whose time counts none says so), the count and
# each stage's share beside the check, so a landing reads its speed off this run and a rise names its stage
retired=$(awk '$2 == "instructions" && $3 == "retired" { print $1 }' "$measured")
echo "— wap1 retired ${retired:-no} instructions compiling wap's compiler"
grep -E '^[a-z ]+: [0-9]+$|^stage costs:' "$measured" | sed 's/^/— /'
if [ -z "$retired" ]; then echo "$SKIPPED this machine's time counts no instructions: wap1 compiles wap's compiler at most $SLOWER_PERCENT% slower than main"; else
compared "wap1 compiles wap's compiler at most $SLOWER_PERCENT% slower than main" "$([ $((retired * 100)) -le $((SELF_COMPILE_INSTRUCTIONS * (100 + SLOWER_PERCENT))) ] && echo "as fast as main" || echo "$retired instructions, main's $SELF_COMPILE_INSTRUCTIONS")" "as fast as main" "$(($retired / 1000000000)) G"
fi
exit $((failures > 0))
