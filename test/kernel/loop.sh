#!/usr/bin/env bash
# test/kernel/loop.sh: every commit that touches wean's kernel, or its parser, is compared with Lean's while editing goes on.
#   loop.sh [kernel|parser]          runs until it is stopped (Ctrl-C or kill): waits for commits, compares each
#   loop.sh [kernel|parser] --once   the newest such commit only
# It runs a copy of the commit's kernels, the one in wap (kernel/) and the one in Lean (wean/Kernel/), or of its parser/, never
# the working tree, on what takes minutes; whole modules, twins and
# the rest of Lean's files are the cloud's (notes/cloud/compare.md). Commits that come during a run are passed over for the
# newest. Read data/loop/latest.txt for the kernel, data/loop/parser.txt for the parser; every group's counts stay in
# history.tsv beside the copies (data/loop, data/loop/parser).
set -uo pipefail
POLL_SECONDS=5
SNAPSHOTS_KEPT=5
NAMES_SHOWN=10
FAST_SECONDS=30         # wean's time for one small file
STOP_SECONDS=5          # what a stopped run gets to end by itself
MUTANT_SOURCE=Init.WF
PARSER_SECONDS=60       # wean's time to read one file, once what it imports is kept
REASONS_SHOWN=30
PARSER_RUNNERS=2
# the folders of a commit that are compared: a kernel each, or the parser
KERNELS=(kernel wean)
# what the kernel in Lean is made with, by scripts/wasm.sh in a tree of its own
MAKING=(host scripts)
# what of the working tree's data that tree starts with, so that only what differs is made anew
MADE=(host lean/narrow/modules lean/seed)

subject=kernel
case ${1-} in kernel | parser) subject=$1; shift ;; esac
HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
LOOP=$TREE/data/loop; LATEST=$LOOP/latest.txt; COMPARE=$TREE/test/$subject/compare.sh
GROUPS_COMPARED=(arena crafted mutants)
TOUCHING=(kernel wean/Kernel)
CLASSES=(alike worst stricter gave-up missing failed no-oracle)
if [ "$subject" = parser ]; then
	LATEST=$LOOP/parser.txt; LOOP=$LOOP/parser
	GROUPS_COMPARED=(Init)
	TOUCHING=(parser)
	CLASSES=(alike worst refused blocked failed other-error no-oracle waiting)
	NAMES_SHOWN=$REASONS_SHOWN
fi
ORACLE=$TREE/data/oracle; MUTANTS=$TREE/data/mutants; CRAFTED=$TREE/data/crafted; LOCK=$LOOP/pid
HISTORY=$LOOP/history.tsv
cd "$TREE" || exit 2

# module_file <module>: its export, made once
module_file() {
	local file=$ORACLE/$1.ndjson
	[ -s "$file" ] || { nice -n 19 bash "$HERE/oracle.sh" export "$1" >"$file.part" && mv "$file.part" "$file"; } || return 1
	echo "$file"
}
# group_files <group>: one path a line
group_files() {
	case $subject/$1 in
		parser/*) find "$TREE/lean/src/$1" -name '*.lean' | sort ;;
		*/arena) find "$TREE/data/lean-kernel-arena/tests" -mindepth 2 -maxdepth 2 -name '*.ndjson' | sort ;;
		*/mutants) find "$MUTANTS" -name '*.ndjson' | sort ;;
		*/crafted) find "$CRAFTED" -name '*.ndjson' | sort ;;
	esac
}
newest() { git log -1 --format=%H -- "${TOUCHING[@]}"; }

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

# run_group <sha> <group> [<kernel>]: the comparison of the group's files
run_group() {
	local sha=$1 group=$2 run=$LOOP/$1 kernel=${3:-kernel} title=$2 results files=() started=$SECONDS counts seconds=$FAST_SECONDS
	[ "$kernel" = kernel ] || title="$group, the kernel in Lean"
	results=$run/$kernel-$group
	report "$sha" "running: $title"
	mapfile -t files < <(group_files "$group")
	[ ${#files[@]} -gt 0 ] || { echo "$title: no files" >>"$run/groups"; return 1; }
	[ "$subject" = kernel ] || { seconds=$PARSER_SECONDS; export ASK_LEAN=no RUNNERS=$PARSER_RUNNERS; }
	WEAN_KERNEL=$run/$kernel WEAN_PARSER=$run/parser COMPARE_SECONDS=$seconds bash "$COMPARE" --results "$results.tsv" "${files[@]}" >/dev/null 2>"$results.err"
	[ -f "$results.tsv" ] || { echo "$title: $(tail -n 1 "$results.err")" >>"$run/groups"; return 1; }
	counts=$(awk -F '\t' -v classes="${CLASSES[*]}" '
		$1 == "alike" { count[$1] += $3; next } { count[$1]++ }
		END { many = split(classes, class, " "); for (at = 1; at <= many; at++) printf "%s%d", (at > 1 ? "\t" : ""), count[class[at]] }' "$results.tsv")
	[ -s "$HISTORY" ] || (IFS=$'\t'; echo "time"$'\t'"sha"$'\t'"group"$'\t'"files"$'\t'"${CLASSES[*]}"$'\t'"seconds") >"$HISTORY"
	printf '%s\t%s\t%s\t%d\t%s\t%d\n' "$(date '+%F %T')" "${sha:0:9}" "$title" ${#files[@]} "$counts" $((SECONDS - started)) >>"$HISTORY"
	awk -F '\t' -v group="$title" -v files=${#files[@]} -v classes="${CLASSES[*]}" -v seconds=$((SECONDS - started)) '
		{ split(classes, class, " "); printf "%s: %d files, %d s,", group, files, seconds; for (at = 1; at <= NF; at++) if ($at || at <= 2) printf " %s %d", class[at], $at; print "" }' <<<"$counts" >>"$run/groups"
}

# own_tree <folder>: the commit's files there get what makes programs of wean's Lean. A file as it is in the working tree keeps
# its time, so that what was made of it there counts as current; any other is newer than all that was made
own_tree() {
	local file part
	(cd "$1" && find "wean" "${MAKING[@]}" -type f) | while IFS= read -r file; do
		if cmp -s "$1/$file" "$TREE/$file"; then touch -r "$TREE/$file" "$1/$file"; else touch "$1/$file"; fi
	done
	for part in "${MADE[@]}"; do
		mkdir -p "$1/data/$(dirname "$part")"
		cp -cRp "$TREE/data/$part" "$1/data/$part" 2>/dev/null || { rm -rf "${1:?}/data/$part"; cp -Rp "$TREE/data/$part" "$1/data/$part"; } || return 1
	done
	[ ! -d "$TREE/data/lean/library" ] || ln -s "$TREE/data/lean/library" "$1/data/lean/library"
	ln -s "$TREE/lean" "$1/lean"
	# the programs' starters name the tree they were made in
	find "$1/data/lean/seed/bin" -type f ! -name '*.cwasm' -exec perl -pi -e "s#\Q$TREE/\E#$1/#g" {} +
}
run_commit() {
	local sha=$1 run=$LOOP/$1 group kernel
	rm -rf "$run"; mkdir -p "$run"
	git archive "$sha" $(git ls-tree --name-only "$sha" kernel parser wean wean-programs.lock "${MAKING[@]}") | tar -x -C "$run"
	if [ ! -f "$run/$subject/main.wap" ]; then
		echo "no $subject/main.wap in this commit: nothing to compare" >"$run/groups"
	else
		if [ "$subject" = parser ]; then
			mkdir -p "$run/data" "$TREE/data/grammar"
			ln -s "$TREE/lean" "$run/lean"; ln -s "$TREE/data/grammar" "$run/data/grammar"
			report "$sha" "warming since $(date +%T)"
			WEAN_PARSER=$run/parser bash "$COMPARE" --warm "${GROUPS_COMPARED[@]}" >"$run/groups"
			[ "$(newest)" = "$sha" ] || { report "$sha" "passed over once warm: a newer commit is there"; return; }
		fi
		if [ "$subject" = parser ]; then KERNELS=(kernel); else own_tree "$run" || echo "the kernel in Lean: its tree was not made" >>"$run/groups"; fi
		for kernel in "${KERNELS[@]}"; do for group in "${GROUPS_COMPARED[@]}"; do run_group "$sha" "$group" "$kernel"; done; done
	fi
	report "$sha" "done"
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
	find "$LOOP" -mindepth 1 -maxdepth 1 -type d -name '????????????????????????????????????????' -exec ls -dt {} + | tail -n "+$((SNAPSHOTS_KEPT + 1))" |
		while IFS= read -r old; do rm -rf "$old"; done
}

case ${1-} in '' | --once) ;; *) sed -n '2,10p' "$0" | cut -c3-; exit 2 ;; esac
mkdir -p "$LOOP"
[ ! -s "$LOCK" ] || ! kill -0 "$(cat "$LOCK")" 2>/dev/null || { echo "loop: already running as $(cat "$LOCK")" >&2; exit 2; }
echo $$ >"$LOCK"
group_pid='' sleeper=''
trap 'stop "$group_pid"; [ -z "$sleeper" ] || kill "$sleeper" 2>/dev/null; rm -f "$LOCK"' EXIT
trap 'exit 143' TERM INT HUP
[ "$subject" = parser ] || [ -s "$MUTANTS/manifest.tsv" ] || python3 -I "$HERE/mutate.py" --source "$(module_file "$MUTANT_SOURCE")" || exit 2
[ "$subject" = parser ] || [ -d "$CRAFTED" ] || python3 -I "$HERE/craft.py" || exit 2

running=
while :; do
	sha=$(newest)
	if [ -n "$sha" ] && [ "$sha" != "$running" ]; then
		if [ -z "$group_pid" ] || ! kill -0 "$group_pid" 2>/dev/null; then
			running=$sha
			prune
			start run_commit "$sha"; group_pid=$started_pid
		fi
	fi
	[ "${1-}" != --once ] || { wait "$group_pid"; group_pid=; exit; }
	sleep "$POLL_SECONDS" & sleeper=$!
	wait "$sleeper"
done
