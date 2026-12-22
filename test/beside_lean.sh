# test/beside_lean.sh: what the comparisons with Lean share (test/kernel/compare.sh, test/parser/compare.sh; source it).
# The script that sources it has a comment of usage from its line 2 on, up to a line that starts with no #, and a function
# one <file> <part>, which leaves the file's rows, tab separated, in <part>.rows: class, file, more
RUNNERS=${RUNNERS:-3}
HERE=$(cd -P "$(dirname "$0")" && pwd -P); TREE=$(cd "$HERE/../.." && pwd -P)
SEED=$TREE/data/seed/wap

usage() { awk 'NR > 1 { if (!/^#/) exit; print substr($0, 3) }' "$0"; exit 2; }
# readable <file>…: ends the script where one is not, or none is given
readable() {
	local file
	[ $# -gt 0 ] || usage
	for file in "$@"; do [ -r "$file" ] || { echo "compare: cannot read $file" >&2; exit 2; }; done
}
# compiled_once <main.wap>: the program compiled before its runs start side by side, by a run on an empty file, whose
# answer says nothing
compiled_once() {
	[ -x "$SEED" ] || { echo "compare: no seed at $SEED" >&2; exit 2; }
	[ -f "$1" ] || { echo "compare: no program at $1" >&2; exit 2; }
	: >"$parts/empty"
	timeout --foreground "$COMPARE_SECONDS" nice -n 19 "$SEED" "$1" "$parts/empty" >/dev/null 2>&1
}
# parts_made: a folder of this run for its parts, gone when it ends
parts_made() {
	mkdir -p "$TREE/data/compare"
	parts=$(mktemp -d "$TREE/data/compare/XXXXXX")
	trap 'rm -rf "$parts"' EXIT
	trap 'exit 143' TERM INT HUP
}
# each_file <file>…: `one` on each, once however often it is given, side by side in runs of this script (--one), the rows by file in $parts/all
each_file() {
	printf '%s\0' "$@" | LC_ALL=C sort -zu | xargs -0 -P "$RUNNERS" -I {} bash "$0" --one {} "$parts" &
	wait $! || { echo "compare: a comparison did not finish" >&2; exit 2; }
	find "$parts" -name '*.rows' -exec cat {} + | LC_ALL=C sort -t "$(printf '\t')" -k 2,2 -s >"$parts/all"
}
# the parts of one file are named by its path
part_of() { echo "$2/$(printf %s "$1" | sha256sum | cut -c1-16)"; }
