#!/usr/bin/env bash
# test/parser/answers.sh: Lean's answers on all of its own files, made one by one for compare.sh to find: Init first, then
# Std, Lean and the tests. Run again it goes on where it stopped. data/parser/answers.tsv: file, how the answer ends
set -uo pipefail
MOST_KILOBYTES=$((2 * 1024 * 1024))
FILES_AT_ONCE=50
AREAS=(src/Init src/Std src/Lean tests)
TREE=$(cd -P "$(dirname "$0")/../.." && pwd -P)
ENDS=$TREE/data/parser/answers.tsv

cd "$TREE" || exit 2
mkdir -p "$TREE/data/parser/answers"
: >"$ENDS.part"
export RUNNERS=1
for area in "${AREAS[@]}"; do
	mapfile -t files < <(find "lean/$area" -name '*.lean' -type f | sort)
	for ((at = 0; at < ${#files[@]}; at += FILES_AT_ONCE)); do
		[ "$(du -sk data/parser/answers | cut -f1)" -lt "$MOST_KILOBYTES" ] || { echo "answers: past the limit of $MOST_KILOBYTES KB at ${files[at]}" >&2; exit 1; }
		nice -n 19 bash test/parser/compare.sh --lean "${files[@]:at:FILES_AT_ONCE}" >>"$ENDS.part" || exit
	done
	echo "$(date '+%F %T') $area: ${#files[@]} files, $(du -sh data/parser/answers | cut -f1) in all"
done
mv "$ENDS.part" "$ENDS"
