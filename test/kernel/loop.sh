#!/usr/bin/env bash
# test/kernel/loop.sh: every commit that touches kernel/ is compared with Lean's kernel while editing goes on.
#   loop.sh          runs until it is stopped (Ctrl-C or kill): waits for commits, compares each
#   loop.sh --once   the newest such commit only
# It runs a copy of the commit's kernel/ in data/loop/<sha>/, never the working tree. A new commit ends the old one's
# run once the fast groups are through; Lean's verdicts on the modules, made once beside it, go on. Read data/loop/latest.txt; every group's counts stay in data/loop/history.tsv.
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
FAST_GROUPS=(arena mutants Init.Prelude)

HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
LOOP=$TREE/data/loop; ORACLE=$TREE/data/oracle; MUTANTS=$TREE/data/mutants; LOCK=$LOOP/pid
HISTORY=$LOOP/history.tsv
ANSWERED=$LOOP/answered  # a file a module, once Lean judged it: yes or no
CLASSES=(alike worst stricter gave-up missing failed no-oracle)
cd "$TREE" || exit 2

# module_file <module>: its export, made once
module_file() {
	local file=$ORACLE/$1.ndjson
	[ -s "$file" ] || { nice -n 19 bash "$HERE/oracle.sh" export "$1" >"$file.part" && mv "$file.part" "$file"; } || return 1
	echo "$file"
}
# group_files <group>: one path a line
group_files() {
	case $1 in
		arena) find "$TREE/data/lean-kernel-arena/tests" -mindepth 2 -maxdepth 2 -name '*.ndjson' | sort ;;
		mutants) find "$MUTANTS" -name '*.ndjson' | sort ;;
		*) module_file "$1" ;;
	esac
}
newest() { git log -1 --format=%H -- kernel; }

# report <sha> <state>: latest.txt anew from the results the run has so far
report() {
	local run=$LOOP/$1
	{
		git log -1 --format='%h %s (%cd)' --date=format:'%F %T' "$1"
		echo "$2"
		cat "$run/groups" 2>/dev/null
		find "$run" -name '*.tsv' -exec cat {} + | NAMES_SHOWN=$NAMES_SHOWN bash "$HERE/compare.sh" --summary
	} >"$LOOP/latest.part"
	mv "$LOOP/latest.part" "$LOOP/latest.txt"
}

# run_group <sha> <group> <command…>: the comparison of the group's files, through the command if one is given
run_group() {
	local sha=$1 group=$2 run=$LOOP/$1 files=() started=$SECONDS counts seconds=$FAST_SECONDS
	shift 2
	report "$sha" "running: $group"
	mapfile -t files < <(group_files "$group")
	[ ${#files[@]} -gt 0 ] || { echo "$group: no files" >>"$run/groups"; return 1; }
	[ $# -eq 0 ] || seconds=$MODULE_SECONDS
	[ "$group" != Init.Prelude ] || seconds=$((FAST_SECONDS * 4))
	WEAN_KERNEL=$run/kernel COMPARE_SECONDS=$seconds "$@" bash "$HERE/compare.sh" --results "$run/$group.tsv" "${files[@]}" >/dev/null 2>"$run/$group.err"
	[ -f "$run/$group.tsv" ] || { echo "$group: $(tail -n 1 "$run/$group.err")" >>"$run/groups"; return 1; }
	counts=$(awk -F '\t' -v classes="${CLASSES[*]}" '
		$1 == "alike" { count[$1] += $3; next } { count[$1]++ }
		END { many = split(classes, class, " "); for (at = 1; at <= many; at++) printf "%s%d", (at > 1 ? "\t" : ""), count[class[at]] }' "$run/$group.tsv")
	[ -s "$HISTORY" ] || (IFS=$'\t'; echo "time"$'\t'"sha"$'\t'"group"$'\t'"files"$'\t'"${CLASSES[*]}"$'\t'"seconds") >"$HISTORY"
	printf '%s\t%s\t%s\t%d\t%s\t%d\n' "$(date '+%F %T')" "${sha:0:9}" "$group" ${#files[@]} "$counts" $((SECONDS - started)) >>"$HISTORY"
	awk -F '\t' -v group="$group" -v files=${#files[@]} -v classes="${CLASSES[*]}" -v seconds=$((SECONDS - started)) '
		{ split(classes, class, " "); printf "%s: %d files, %d s,", group, files, seconds; for (at = 1; at <= NF; at++) if ($at || at <= 2) printf " %s %d", class[at], $at; print "" }' <<<"$counts" >>"$run/groups"
	! grep -q '^failed' "$run/$group.tsv"
}

run_commit() {
	local sha=$1 run=$LOOP/$1 group
	rm -rf "$run"; mkdir -p "$run"
	git archive "$sha" kernel | tar -x -C "$run"
	if [ ! -f "$run/kernel/main.wap" ]; then
		echo "no kernel/main.wap in this commit: nothing to compare" >"$run/groups"
	else
		for group in "${FAST_GROUPS[@]}"; do run_group "$sha" "$group"; done
		touch "$run/fast"
		for group in "${MODULES[@]}"; do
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

case ${1-} in '' | --once) ;; *) sed -n '2,6p' "$0" | cut -c3-; exit 2 ;; esac
mkdir -p "$LOOP"
[ ! -s "$LOCK" ] || ! kill -0 "$(cat "$LOCK")" 2>/dev/null || { echo "loop: already running as $(cat "$LOCK")" >&2; exit 2; }
echo $$ >"$LOCK"
group_pid='' lean_pid='' sleeper=''
trap 'stop "$group_pid"; stop "$lean_pid"; [ -z "$sleeper" ] || kill "$sleeper" 2>/dev/null; rm -f "$LOCK"' EXIT
trap 'exit 143' TERM INT HUP
[ -s "$MUTANTS/manifest.tsv" ] || python3 -I "$HERE/mutate.py" --source "$(module_file "$MUTANT_SOURCE")" || exit 2
rm -rf "$ANSWERED"; mkdir -p "$ANSWERED"
start ask_lean; lean_pid=$started_pid

running=
while :; do
	sha=$(newest)
	if [ -n "$sha" ] && [ "$sha" != "$running" ]; then
		if [ -z "$group_pid" ] || [ -f "$LOOP/$running/fast" ] || ! kill -0 "$group_pid" 2>/dev/null; then
			[ -z "$group_pid" ] || ! kill -0 "$group_pid" 2>/dev/null || { stop "$group_pid"; report "$running" "cut short by ${sha:0:9}"; }
			running=$sha
			rm -f "$LOOP/$sha/fast"
			start run_commit "$sha"; group_pid=$started_pid
			prune
		fi
	fi
	[ "${1-}" != --once ] || { wait "$group_pid"; group_pid=; exit; }
	sleep "$POLL_SECONDS" & sleeper=$!
	wait "$sleeper"
done
