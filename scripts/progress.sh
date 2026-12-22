#!/usr/bin/env bash
# scripts/progress.sh [<path>…]: how far wean is with Lean's own .lean files (AGENTS.md "How progress is measured"): how
# many parse, how many elaborate, how many run with the same output; all of them, or those under the given paths of
# lean/. Then the kernel's count, from the last comparison (test/kernel/loop.sh).
# A file parses when `wap parser/main.wap <file>` ends with 0, elaborates when `wean elaborate <file>` does, and runs alike when
# `wean run <file>` does and prints what Lean's suite expects beside it (<file>.out.expected), nothing where it expects
# nothing. The files Lean's suite expects to fail (elab_fail) may end with 1.
# A file is asked for the next step only once it has passed the one before.
set -uo pipefail
TREE=$(cd -P "$(dirname "$0")/.." && pwd -P)
WEAN=${WEAN:-$TREE/data/seed/wean}
PARSE=("$TREE/data/seed/wap" parser/main.wap)
AREAS=(src/Init src/Std src/Lean tests)
RUNNERS=3
FILE_SECONDS=20         # wean's time for one step of one file
EXPECTED=.out.expected
LATEST=$TREE/data/loop/latest.txt

# asked <file> <command…>: the command's answer about the file, and whether it is the end Lean's suite expects
asked() {
	local file=$1 status
	shift
	timeout "$FILE_SECONDS" nice -n 19 "$@" "$file" 2>&1
	status=$?
	[ $status = 0 ] || [[ $status = 1 && $file = */elab_fail/* ]]
}
# steps <file>: how many of the three it passes
steps() {
	local expected=/dev/null
	[ ! -f "$1$EXPECTED" ] || expected=$1$EXPECTED
	asked "$1" "${PARSE[@]}" >/dev/null || { echo 0; return; }
	[ -x "$WEAN" ] && asked "$1" "$WEAN" elaborate >/dev/null || { echo 1; return; }
	if asked "$1" "$WEAN" run | cmp -s - "$expected"; then echo 3; else echo 2; fi
}
if [ "${1-}" = --steps ]; then steps "$2"; exit; fi

cd "$TREE" || exit 2   # where the parser finds its grammar
[ $# -gt 0 ] || set -- "${AREAS[@]}"
printf '%-12s %7s %7s %10s %10s\n' '' files parse elaborate 'run alike'
for area in "$@" ; do
	find "lean/$area" -name '*.lean' -type f -print0 | xargs -0 -P "$RUNNERS" -I {} bash "$TREE/scripts/progress.sh" --steps {} |
		awk -v area="$area" '{ for (step = 1; step <= $1; step++) passed[step]++ } END { print area, NR, passed[1] + 0, passed[2] + 0, passed[3] + 0 }'
done | awk '
	function row() { printf "%-12s %7d %7d %10d %10d\n", $1, $2, $3, $4, $5 }
	{ row(); for (at = 2; at <= 5; at++) sum[at] += $at }
	END { $1 = "all"; for (at = 2; at <= 5; at++) $at = sum[at]; row() }'
[ -x "$WEAN" ] || echo "none elaborated or run: there is no wean command ($WEAN)"
echo
if [ -f "$LATEST" ]; then
	echo "kernel, declarations with Lean's verdict, at $(head -n 1 "$LATEST"), $(sed -n 2p "$LATEST"):"
	grep -E '^[A-Za-z.]+: [0-9]+ files' "$LATEST"
	grep '^WORST' "$LATEST"
else
	echo "kernel: not compared yet (test/kernel/loop.sh)"
fi
