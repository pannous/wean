#!/usr/bin/env bash
# test/part.sh: one part of a comparison with Lean too long for one machine (notes/cloud/compare.md).
#   part.sh kernel <number>/<parts> [<Init|Std|Lean>…]             every module, alone (test/kernel/alone.sh)
#   part.sh twins  <number>/<parts> [<Init|Std|Lean>…]             the same with mutants beside each declaration (mutate.py)
#   part.sh parser <number>/<parts> [<Init|Std|Lean|tests/elab>…]  every file of these folders
#   part.sh read   <number>/<parts> [<tests/elab|tests/elab_fail|tests/elab_bench|tests/server_interactive|…>…]  Lean's tests, run by wean
#   part.sh lake   <number>/<parts> [<tests/pkg|tests/lake/tests|tests/lake/examples>…]  packages, built and run by wean's lake
#   part.sh script <number>/<parts> [<tests/docparse|tests/misc|tests/server|doc/examples|…>…]  files judged by the script of their folder
#   part.sh library <number>/<parts> [<Init|Std|Lean|lake/Lake>…]  Lean's library, compiled by wean, against the files Lean ships
#   part.sh package <number>/<parts> [<package>…]  packages of others (test/backend/packages.txt), built by wean's lake and by Lean's
#   part.sh certificates <number>/<parts> [<module>…]  a certificate for every theorem of Lean's library, the packages and Mathlib (test/certificates/library.sh)
# The files are dealt out in turn, so the parts take alike. The counts, causes and shortest examples so far are written
# to notes/cloud/results/<job>-<areas>-<number>-of-<parts>.md after each batch; all rows, and the kernel's
# files that are not alike, stay in data/part/<the same name>. Run again it goes on where it stopped.
set -uo pipefail
BATCH=48
SECONDS_A_FILE=600
SECONDS_A_TEST=120
CAUSES_SHOWN=40
LIBRARY_AREAS=(Init Std Lean lake/Lake)
KERNEL_AREAS=(Init Std Lean)
PARSER_AREAS=(Init Std Lean tests/elab)
READ_AREAS=(tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench)
LAKE_AREAS=(tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir)
SCRIPT_AREAS=(tests/docparse tests/misc tests/server doc/examples doc/examples/compiler)

mapfile -t PACKAGE_AREAS < <(bash "$(dirname "$0")/backend/packages.sh" --list)

usage() { sed -n '3,11p' "$0" | cut -c3- >&2; exit 2; }
tree=$(cd -P "$(dirname "$0")/.." && pwd -P); cd "$tree" || exit 2
[ $# -ge 2 ] || usage
job=$1 number=${2%/*} parts=${2#*/}
shift 2
[ "$job" != certificates ] || exec bash test/certificates/library.sh "$number/$parts" "$@"
# what is compared, and the folder of its source
subject=kernel comparison=compare.sh
# the kernel that wean's lean runs on, not the one it was built with
export WEAN_KERNEL=$tree/wean
case $job in kernel | twins) areas=("${KERNEL_AREAS[@]}") ;; parser) subject=parser areas=("${PARSER_AREAS[@]}") ;; read) subject=backend areas=("${READ_AREAS[@]}") ;; library) subject=backend areas=("${LIBRARY_AREAS[@]}") ;; lake) subject=backend areas=("${LAKE_AREAS[@]}") ;; script) subject=backend areas=("${SCRIPT_AREAS[@]}") ;; package) subject=backend comparison=packages.sh areas=("${PACKAGE_AREAS[@]}") ;; *) usage ;; esac
[[ $number =~ ^[1-9][0-9]*$ && $parts =~ ^[1-9][0-9]*$ && $number -le $parts ]] || usage
[ $# -eq 0 ] || areas=("$@")
name=$job-$(IFS=-; echo "${areas[*]//\//-}")-$number-of-$parts
work=$tree/data/part/$name results=$tree/notes/cloud/results/$name.md
source=wean; [ "$subject" != parser ] || source=parser
commit=$(git log -1 --format=%h -- "$source")
[ -z "$(git status --porcelain -- "$source" test)" ] || { echo "part: $source/ or test/ is not as committed, so its results would name no commit" >&2; exit 2; }
export COMPARE_SECONDS=$SECONDS_A_FILE SECONDS_EACH=$SECONDS_A_TEST

# everything: a module or a file a line, all parts together
everything() {
	local area
	if [ "$subject" = kernel ]; then bash test/kernel/alone.sh modules "${areas[@]}"; return; fi
	if [ "$job" = lake ] || [ "$job" = script ]; then bash test/backend/compare.sh --list "${areas[@]/#/lean/}"; return; fi
	if [ "$job" = package ]; then printf '%s\n' "${areas[@]}"; return; fi
	for area in "${areas[@]}"; do
		case $area in tests/*) find "lean/$area" -maxdepth 1 -name '*.lean' ! -name run_test.lean -type f ;; *) find "lean/src/$area" -name '*.lean' -type f ;; esac
	done | LC_ALL=C sort
}
report() { # <how many of $mine are done>
	local compared=$1
	# a package gives a row for each of its modules
	[ "$job" != package ] || compared=$(find "$work" -maxdepth 1 -name '*.tsv' -exec cat {} + | wc -l)
	{
		echo "# $job: ${areas[*]}, part $number of $parts"
		echo
		echo "Commit $commit, $(uname -sm), $compared of $((compared + ${#mine[@]} - $1)) files, $(date '+%F %T')."
		echo
		echo '```'
		find "$work" -maxdepth 1 -name '*.tsv' -exec cat {} + | NAMES_SHOWN=$CAUSES_SHOWN bash "test/$subject/compare.sh" --summary
		echo '```'
	} >"$results.new"
	mv "$results.new" "$results"
}

mapfile -t mine < <(everything | awk -v number="$number" -v parts="$parts" 'NR % parts == number % parts')
[ ${#mine[@]} -gt 0 ] || { echo "part: nothing in part $number of $parts" >&2; exit 2; }
[ "$(cat "$work/commit" 2>/dev/null)" = "$commit" ] || rm -rf "$work"
mkdir -p "$work" "$(dirname "$results")"
echo "$commit" >"$work/commit"
# the modules the files import are read first: those of the areas themselves, all of Lean's for its tests
warmed=("${areas[@]}")
[[ " ${areas[*]}" != *" tests/"* ]] || warmed=()
# a command of wean, unless the setup has made it of the same sources
command_made() { bash scripts/wasm.sh current "$1" || bash scripts/wasm.sh "$1"; }
[ "$subject" != backend ] || command_made wean || exit 2
case $job in lake | script | package) command_made lake || exit 2 ;; esac
[ "$subject" != parser ] || bash test/parser/compare.sh --warm ${warmed[@]+"${warmed[@]}"} || exit 2
[ "$job" != package ] || BATCH=1
for ((at = 0; at < ${#mine[@]}; at += BATCH)); do
	rows=$work/$(printf %05d "$at").tsv
	[ ! -s "$rows" ] || continue
	files=("${mine[@]:at:BATCH}")
	if [ "$subject" = kernel ]; then
		rm -rf "$work/files"
		bash test/kernel/alone.sh export "$work/files" "${files[@]}" || { echo "part: a module was not exported" >&2; exit 2; }
		[ "$job" = kernel ] || for module in "${files[@]}"; do
			file=$work/files/$module.ndjson
			python3 -I test/kernel/mutate.py --twins "$file.twins" --source "$file" >/dev/null && mv "$file.twins" "$file" || { echo "part: no mutants of $module" >&2; exit 2; }
		done
		files=("${files[@]/#/$work/files/}"); files=("${files[@]/%/.ndjson}")
	fi
	bash "test/$subject/$comparison" --results "$rows.part" "${files[@]}" >/dev/null
	[ -s "$rows.part" ] || { echo "part: the comparison gave no rows" >&2; exit 2; }
	if [ "$subject" = kernel ]; then
		mkdir -p "$work/differing"
		awk -F '\t' '$1 != "alike" { print $2 }' "$rows.part" | sort -u | while IFS= read -r file; do mv "$file" "$work/differing/"; done
	fi
	mv "$rows.part" "$rows"
	report $((at + BATCH < ${#mine[@]} ? at + BATCH : ${#mine[@]}))
done
rm -rf "$work/files"
cat "$results"
