#!/usr/bin/env bash
# test/kernel/loop.sh: every commit that touches wean's kernel, or its parser, is compared with Lean's while editing goes on.
#   loop.sh [kernel|parser]          runs until it is stopped (Ctrl-C or kill): waits for commits, compares each
#   loop.sh [kernel|parser] --once   the newest such commit only
# It runs a copy of the commit's kernel/ and parser/, never the working tree. A new commit ends the old one's run once the
# fast groups are through, but never while the parser is warmed; Lean's verdicts on the kernel's modules, made once beside it, go on. Read data/loop/latest.txt
# for the kernel, data/loop/parser.txt for the parser; every group's counts stay in history.tsv beside the copies
# (data/loop, data/loop/parser).
set -uo pipefail
POLL_SECONDS=5
SNAPSHOTS_KEPT=5
NAMES_SHOWN=10
FAST_SECONDS=30         # wean's time for one small file
MODULE_SECONDS=1800     # and for one module
LEAN_MODULE_SECONDS=7200 # Lean's time for one module, spent once
STOP_SECONDS=5          # what a stopped run gets to end by itself
# whole modules, the smaller first; each holds all it imports, so one that does not finish ends the list
MODULES=(Init.SizeOf Init.Core Init.WF Init.Data.List.Basic Init.Data.Array.Basic Init.Omega Init.Data.BitVec.Lemmas Init)
MUTANT_SOURCE=Init.WF
PARSER_SECONDS=60       # wean's time to read one file, once what it imports is kept
WARMED=(Init Std Lean)  # imported once by each version of the parser, which keeps what every module adds to the grammar
WARM_SECONDS=14400
WARM_MEMORY_GB=8
REASONS_SHOWN=30
PARSER_RUNNERS=2

subject=kernel
case ${1-} in kernel | parser) subject=$1; shift ;; esac
HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
LOOP=$TREE/data/loop; LATEST=$LOOP/latest.txt; COMPARE=$TREE/test/$subject/compare.sh
FAST_GROUPS=(arena crafted mutants Init.Prelude twins)
TWIN_SOURCES=(Init.Prelude Init.Core)  # whole modules, each declaration followed by mutants of it
CLASSES=(alike worst stricter gave-up missing failed no-oracle)
if [ "$subject" = parser ]; then
	LATEST=$LOOP/parser.txt; LOOP=$LOOP/parser
	FAST_GROUPS=(Init); MODULES=(Std Lean tests/elab)
	CLASSES=(alike worst refused blocked failed other-error verso no-oracle waiting)
	NAMES_SHOWN=$REASONS_SHOWN
fi
ORACLE=$TREE/data/oracle; MUTANTS=$TREE/data/mutants; CRAFTED=$TREE/data/crafted; TWINS=$TREE/data/twins; LOCK=$LOOP/pid
HISTORY=$LOOP/history.tsv
ANSWERED=$LOOP/answered  # a file a module, once Lean judged it: yes or no
cd "$TREE" || exit 2

# module_file <module>: its export, made once
module_file() {
	local file=$ORACLE/$1.ndjson
	[ -s "$file" ] || { nice -n 19 bash "$HERE/oracle.sh" export "$1" >"$file.part" && mv "$file.part" "$file"; } || return 1
	echo "$file"
}
# twins_file <module>: its export with mutants beside each declaration, made once
twins_file() {
	local file=$TWINS/$1.ndjson source
	[ -s "$TWINS/$1.tsv" ] || { source=$(module_file "$1") && python3 -I "$HERE/mutate.py" --twins "$file" --source "$source" >&2; } || return 1
	echo "$file"
}
# group_files <group>: one path a line
group_files() {
	case $subject/$1 in
		parser/tests/*) find "$TREE/lean/$1" -maxdepth 1 -name '*.lean' -type f | sort ;;
		parser/*) find "$TREE/lean/src/$1" -name '*.lean' | sort ;;
		*/arena) find "$TREE/data/lean-kernel-arena/tests" -mindepth 2 -maxdepth 2 -name '*.ndjson' | sort ;;
		*/mutants) find "$MUTANTS" -name '*.ndjson' | sort ;;
		*/crafted) find "$CRAFTED" -name '*.ndjson' | sort ;;
		*/twins) for module in "${TWIN_SOURCES[@]}"; do twins_file "$module"; done ;;
		*) module_file "$1" ;;
	esac
}
newest() { git log -1 --format=%H -- "$subject"; }

# report <sha> <state>: latest.txt anew from the results the run has so far
report() {
	local run=$LOOP/$1
	{
		git log -1 --format='%h %s (%cd)' --date=format:'%F %T' "$1"
		echo "$2"
		cat "$run/groups" 2>/dev/null
		find "$run" -name '*.tsv' -exec cat {} + | NAMES_SHOWN=$NAMES_SHOWN bash "$COMPARE" --summary
	} >"$LATEST.part"
	mv "$LATEST.part" "$LATEST"
}

# run_group <sha> <group> <command…>: the comparison of the group's files, through the command if one is given
run_group() {
	local sha=$1 group=$2 run=$LOOP/$1 results=$LOOP/$1/${2//\//-} files=() started=$SECONDS counts seconds=$FAST_SECONDS
	shift 2
	report "$sha" "running: $group"
	mapfile -t files < <(group_files "$group")
	[ ${#files[@]} -gt 0 ] || { echo "$group: no files" >>"$run/groups"; return 1; }
	[ $# -eq 0 ] || seconds=$MODULE_SECONDS
	case $group in Init.Prelude | twins) seconds=$((FAST_SECONDS * 4)) ;; esac
	[ "$subject" = kernel ] || { seconds=$PARSER_SECONDS; export ASK_LEAN=no RUNNERS=$PARSER_RUNNERS; }
	WEAN_KERNEL=$run/kernel WEAN_PARSER=$run/parser COMPARE_SECONDS=$seconds "$@" bash "$COMPARE" --results "$results.tsv" "${files[@]}" >/dev/null 2>"$results.err"
	[ -f "$results.tsv" ] || { echo "$group: $(tail -n 1 "$results.err")" >>"$run/groups"; return 1; }
	counts=$(awk -F '\t' -v classes="${CLASSES[*]}" '
		$1 == "alike" { count[$1] += $3; next } { count[$1]++ }
		END { many = split(classes, class, " "); for (at = 1; at <= many; at++) printf "%s%d", (at > 1 ? "\t" : ""), count[class[at]] }' "$results.tsv")
	[ -s "$HISTORY" ] || (IFS=$'\t'; echo "time"$'\t'"sha"$'\t'"group"$'\t'"files"$'\t'"${CLASSES[*]}"$'\t'"seconds") >"$HISTORY"
	printf '%s\t%s\t%s\t%d\t%s\t%d\n' "$(date '+%F %T')" "${sha:0:9}" "$group" ${#files[@]} "$counts" $((SECONDS - started)) >>"$HISTORY"
	awk -F '\t' -v group="$group" -v files=${#files[@]} -v classes="${CLASSES[*]}" -v seconds=$((SECONDS - started)) '
		{ split(classes, class, " "); printf "%s: %d files, %d s,", group, files, seconds; for (at = 1; at <= NF; at++) if ($at || at <= 2) printf " %s %d", class[at], $at; print "" }' <<<"$counts" >>"$run/groups"
	! grep -q '^failed' "$results.tsv"
}

# warm <sha>: the parser reads every module of Lean once; the runs that compare then find what each adds. One after the
# other, for each holds the one before
warm() {
	local sha=$1 run=$LOOP/$1 module started
	for module in "${WARMED[@]}"; do
		report "$sha" "warming: import $module, since $(date +%T)"
		started=$SECONDS
		echo "import $module" >"$run/$module.lean"
		(cd "$run" && "$TREE/scripts/guarded.sh" --memory-gb "$WARM_MEMORY_GB" --seconds "$WARM_SECONDS" nice -n 19 "$TREE/data/seed/wap" "$run/parser/main.wap" "$run/$module.lean") >"$run/$module.warm" 2>&1
		echo "import $module: $((SECONDS - started)) s, $(grep . "$run/$module.warm" | tail -n 1 | LC_ALL=C cut -c1-300)" >>"$run/groups"
	done
}

run_commit() {
	local sha=$1 run=$LOOP/$1 group
	rm -rf "$run"; mkdir -p "$run"
	git archive "$sha" $(git ls-tree --name-only "$sha" kernel parser) | tar -x -C "$run"
	if [ ! -f "$run/$subject/main.wap" ]; then
		echo "no $subject/main.wap in this commit: nothing to compare" >"$run/groups"
	else
		if [ "$subject" = parser ]; then
			mkdir -p "$run/data" "$TREE/data/grammar"
			ln -s "$TREE/lean" "$run/lean"; ln -s "$TREE/data/grammar" "$run/data/grammar"
			warm "$sha"
			[ "$(newest)" = "$sha" ] || { report "$sha" "passed over once warm: a newer commit is there"; return; }
		fi
		for group in "${FAST_GROUPS[@]}"; do run_group "$sha" "$group"; done
		touch "$run/fast"
		for group in "${MODULES[@]}"; do
			[ "$subject" = kernel ] || { run_group "$sha" "$group"; continue; }
			report "$sha" "waiting for Lean's own verdicts: $group"
			lean_answered "$group" || { echo "$group: Lean gave no verdicts" >>"$run/groups"; continue; }
			run_group "$sha" "$group" bash "$TREE/scripts/job-slot.sh" || { echo "$group did not finish: the larger modules, which hold it, were not tried" >>"$run/groups"; break; }
		done
	fi
	touch "$run/fast"
	report "$sha" "done"
}

# Lean's verdicts on each module, kept by compare.sh: a new commit does not end this
ask_lean() {
	local module file answer
	for module in "${MODULES[@]}"; do
		answer=no
		file=$(module_file "$module") && LEAN_SECONDS=$LEAN_MODULE_SECONDS bash "$TREE/scripts/job-slot.sh" bash "$HERE/compare.sh" --lean "$file" |
			awk -F '\t' '$1 == "no-oracle" { failed = 1 } END { exit failed || !NR }' && answer=yes
		echo $answer >"$ANSWERED/$module"
	done
}
lean_answered() {
	until [ -s "$ANSWERED/$1" ]; do sleep "$POLL_SECONDS"; done
	[ "$(cat "$ANSWERED/$1")" = yes ]
}

# start <function> [argument…]: it runs as started_pid, in a process group of its own, so that all of it can be stopped
start() { set -m; "$@" & started_pid=$!; set +m; }
# stop <pid>: the group ended, nothing of it left
stop() {
	[ -n "$1" ] || return 0
	kill -TERM -- "-$1" 2>/dev/null && {
		for _ in $(seq $((STOP_SECONDS * 10))); do kill -0 -- "-$1" 2>/dev/null || break; sleep 0.1; done
		kill -KILL -- "-$1" 2>/dev/null
	}
	wait "$1" 2>/dev/null
}
# the copies of old commits, all but the newest ones
prune() {
	find "$LOOP" -mindepth 1 -maxdepth 1 -type d -name '????????????????????????????????????????' -exec stat -f '%m %N' {} + | sort -rn | tail -n "+$((SNAPSHOTS_KEPT + 1))" | cut -d' ' -f2- |
		while IFS= read -r old; do rm -rf "$old"; done
}

case ${1-} in '' | --once) ;; *) sed -n '2,9p' "$0" | cut -c3-; exit 2 ;; esac
mkdir -p "$LOOP"
[ ! -s "$LOCK" ] || ! kill -0 "$(cat "$LOCK")" 2>/dev/null || { echo "loop: already running as $(cat "$LOCK")" >&2; exit 2; }
echo $$ >"$LOCK"
group_pid='' lean_pid='' sleeper=''
trap 'stop "$group_pid"; stop "$lean_pid"; [ -z "$sleeper" ] || kill "$sleeper" 2>/dev/null; rm -f "$LOCK"' EXIT
trap 'exit 143' TERM INT HUP
[ "$subject" = parser ] || [ -s "$MUTANTS/manifest.tsv" ] || python3 -I "$HERE/mutate.py" --source "$(module_file "$MUTANT_SOURCE")" || exit 2
[ "$subject" = parser ] || [ -d "$CRAFTED" ] || python3 -I "$HERE/craft.py" || exit 2
if [ "$subject" = kernel ]; then
	rm -rf "$ANSWERED"; mkdir -p "$ANSWERED"
	start ask_lean; lean_pid=$started_pid
fi

running=
while :; do
	sha=$(newest)
	if [ -n "$sha" ] && [ "$sha" != "$running" ]; then
		if [ -z "$group_pid" ] || [ -f "$LOOP/$running/fast" ] || ! kill -0 "$group_pid" 2>/dev/null; then
			[ -z "$group_pid" ] || ! kill -0 "$group_pid" 2>/dev/null || { stop "$group_pid"; report "$running" "cut short by ${sha:0:9}"; }
			running=$sha
			rm -f "$LOOP/$sha/fast"
			prune
			start run_commit "$sha"; group_pid=$started_pid
		fi
	fi
	[ "${1-}" != --once ] || { wait "$group_pid"; group_pid=; exit; }
	sleep "$POLL_SECONDS" & sleeper=$!
	wait "$sleeper"
done
