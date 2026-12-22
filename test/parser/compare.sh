#!/usr/bin/env bash
# test/parser/compare.sh: wean's parser against Lean's own (oracle.sh), command by command, in the form of notes/parser.md.
#   compare.sh [--results <file.tsv>] <file.lean>…   both on each file; a summary: another tree first, then why wean
#                                                    stopped, the most frequent cause first, each with its shortest line
#   compare.sh --lean <file.lean>…                   only how Lean's answer ends, a line each: file, tab, last line
#   compare.sh --warm                                the parser reads every module of Lean once and keeps what each adds to
#                                                    the grammar, which every later run finds; a line for each root
# Lean's answers are kept packed in data/parser/answers by the hash of file and Syntax.lean.
# Exit: 1 wean reads another tree or goes on where Lean stops, 2 Lean could not be asked, 3 any other difference, 0 all alike.
# Counted apart: files held up by an import that is not read whole, once for each such import.
# WEAN_PARSER: the folder of the parser to run (default parser/; the folder above it holds lean/ and data/grammar), COMPARE_SECONDS: wean's time for one file,
# ASK_LEAN=no: files whose answer is not kept yet are counted as waiting, not asked.
set -uo pipefail
source "$(dirname "$0")/../beside_lean.sh"
NAMES_SHOWN=${NAMES_SHOWN:-10}
TREES_SHOWN=5           # of the files that part in the text of an error
TREE_WIDTH=160          # what is shown of a tree, around the first difference
LEAN_SECONDS=300
LEAN_MEMORY_GB=8
WARMED=(Init Std Lean)  # one after the other, for each holds the one before
WARM_SECONDS=14400
WARM_MEMORY_GB=8
ANSWERS=$TREE/data/parser/answers
export WEAN_PARSER=${WEAN_PARSER:-$TREE/parser} COMPARE_SECONDS=${COMPARE_SECONDS:-60}

# kept_answer <file>: where its answer is kept, or will be
kept_answer() { echo "$ANSWERS/$(cat "$HERE/Syntax.lean" "$1" | sha256sum | cut -d' ' -f1).gz"; }
# lean_answer <file>: the path of the kept answer, made first where there is none
lean_answer() {
	local kept fresh status
	kept=$(kept_answer "$1")
	if [ ! -f "$kept" ]; then
		fresh=$kept.$$
		"$TREE/scripts/guarded.sh" --memory-gb "$LEAN_MEMORY_GB" --seconds "$LEAN_SECONDS" nice -n 19 bash "$HERE/oracle.sh" syntax "$1" 2>"$fresh.err" | gzip >"$fresh"
		status=${PIPESTATUS[0]}
		[ "$status" = 0 ] || { echo "the oracle ended with $status: $(tail -n 1 "$fresh.err")" >&2; rm -f "$fresh" "$fresh.err"; return 1; }
		rm -f "$fresh.err"; mv "$fresh" "$kept"
	fi
	echo "$kept"
}

# one <file> <part>: the file's row: class, file, the command where the two part, Lean's side, wean's side; for refused
# Lean's side is the source line; and a row alike with the commands read alike up to there and all of Lean's
one() {
	local file=$1 part=$2 lean last at status=0
	if [ "${ASK_LEAN:-yes}" = no ] && [ ! -f "$(kept_answer "$file")" ]; then printf 'waiting\t%s\n' "$file" >"$part.rows"; return; fi
	if ! lean=$(lean_answer "$file" 2>"$part.err"); then
		printf 'no-oracle\t%s\t\t%s\t\n' "$file" "$(tail -n 1 "$part.err" | tr '\t' ' ')" >"$part.rows"; return
	fi
	gzip -dc "$lean" >"$part.lean"
	last=$(tail -n 1 "$part.lean" | tr '\t' ' ')
	if [ "$MODE" = lean ]; then printf 'lean\t%s\t%s\n' "$file" "$last" >"$part.rows"; rm "$part.lean"; return; fi
	if [[ $last = no-oracle* ]]; then printf 'no-oracle\t%s\t\t%s\t\n' "$file" "${last#no-oracle }" >"$part.rows"; rm "$part.lean"; return; fi
	cd "$WEAN_PARSER/.." && timeout --foreground "$COMPARE_SECONDS" nice -n 19 "$SEED" "$WEAN_PARSER/main.wap" "$file" >"$part.wean" 2>"$part.err" || status=$?
	LC_ALL=C awk -v file="$file" -v status="$status" -v seconds="$COMPARE_SECONDS" -v width="$TREE_WIDTH" -v said="$(tail -n 1 "$part.err" | tr '\t' ' ')" '
		function row(class, theirs, ours) { print class "\t" file "\t" at "\t" theirs "\t" ours }
		function source_line(wanted,   line, number) {
			while ((getline line <file) > 0) if (++number == wanted) { gsub(/\t/, " ", line); sub(/^ +/, "", line); return substr(line, 1, width) }
			return "(the end of the file)"
		}
		{ gsub(/\t/, " ") }
		FILENAME == ARGV[1] { lean[++leans] = $0; next }
		/^$/ { next }
		{ wean[++weans] = $0 }
		END {
			for (at = 1; at <= leans && at <= weans && lean[at] == wean[at]; at++);
			whole = at > leans && at > weans
			theirs = lean[at]; ours = wean[at]
			if (whole);
			else if (at > weans || ours !~ /^(\(|-$|error |parsed )/)
				row("failed", source_line(1), (status == 124 ? "over " seconds " s" : "status " status) ": " (ours == "" ? said : ours))
			else if (ours ~ /^error / && theirs ~ /^error /) row("other-error", theirs, ours)
			else if (match(ours, /^error [0-9]+:[0-9]+: the import [^ ]+ is not read whole: /)) row("blocked", "", substr(ours, 12))
			else if (ours ~ /^error /) {
				match(ours, /^error [0-9]+:[0-9]+: /)
				split(substr(ours, 7), place, ":")
				row("refused", place[1] ":" place[2] ": " source_line(place[1] + 0), substr(ours, RLENGTH + 1))
			} else print "parting\t" at
			at = (at > leans ? leans : at) - 1
			print "alike\t" file "\t" at "\t" leans - 1 "\t" whole + 0
		}' "$part.lean" "$part.wean" >"$part.rows"
	if at=$(grep '^parting' "$part.rows"); then
		python3 -I "$HERE/parting.py" "$file" "$part.lean" "$part.wean" "${at#*$'\t'}" "$TREE_WIDTH" >"$part.parted" ||
			printf 'worst\t%s\t%s\t\t\tparting.py failed\t1: \n' "$file" "${at#*$'\t'}" >"$part.parted"
		grep -v '^parting' "$part.rows" >>"$part.parted"; mv "$part.parted" "$part.rows"
	fi
	rm -f "$part.lean" "$part.wean" "$part.err"
}

warm() {
	local module started
	for module in "${WARMED[@]}"; do
		started=$SECONDS
		echo "import $module" >"$parts/warm.lean"
		(cd "$WEAN_PARSER/.." && "$TREE/scripts/guarded.sh" --memory-gb "$WARM_MEMORY_GB" --seconds "$WARM_SECONDS" nice -n 19 "$SEED" "$WEAN_PARSER/main.wap" "$parts/warm.lean") >"$parts/warm" 2>&1
		echo "import $module: $((SECONDS - started)) s, $(grep . "$parts/warm" | tail -n 1 | LC_ALL=C cut -c1-300)"
	done
}

# summary: the rows on stdin counted, the other trees and the reasons of the stops with the most files
summary() {
	LC_ALL=C awk -F '\t' -v shown="$NAMES_SHOWN" -v trees_shown="$TREES_SHOWN" -v width="$TREE_WIDTH" -v tree="$TREE/" '
		BEGIN {
			title["worst"] = "WORST: wean reads another tree, or on where Lean stops"; title["refused"] = "wean stops, Lean goes on"
			title["blocked"] = "held up by an import that wean does not read whole"
			title["other-error"] = "both stop, with other errors"; title["failed"] = "failed runs of wean"; title["no-oracle"] = "Lean could not be asked"
			classes = split("worst refused failed other-error blocked no-oracle", class_at, " ")
		}
		{ sub("^" tree, "", $2) }
		$1 == "alike" { files++; alike += $3; commands += $4; whole += $5; next }
		$1 == "waiting" { waiting++; next }
		{ total[$1]++ }
		$1 == "no-oracle" { files++ }
		# one entry a file where each is of its own, one a reason elsewhere
		$1 == "other-error" {
			if (total[$1] <= trees_shown) said[$1] = said[$1] "    [" $2 "] command " $3 "\n        Lean: " $4 "\n        wean: " $5 "\n"
			next
		}
		{
			reason = $1 == "no-oracle" ? $4 : $1 == "worst" ? $6 : $5
			if (!(($1, reason) in times)) reasons[$1, ++kinds[$1]] = reason
			times[$1, reason]++
			example = $1 == "no-oracle" || $1 == "blocked" ? $2 : $2 ":" ($1 == "worst" ? $7 "\n           Lean: " $4 "\n           wean: " $5 : $4)
			size = length($1 == "worst" ? $7 : $1 == "blocked" ? $2 : $4)
			if (!(($1, reason) in shortest) || size < shortest[$1, reason]) { shortest[$1, reason] = size; examples[$1, reason] = example }
		}
		END {
			for (at = 1; at <= classes; at++) {
				class = class_at[at]
				if (class != "worst" && !total[class]) continue
				printf "%s: %d files\n%s", title[class], total[class], said[class]
				if (!kinds[class]) { if (total[class] > trees_shown) printf "    … %d more\n", total[class] - trees_shown; continue }
				for (number = 1; number <= kinds[class] && number <= shown; number++) {
					best = 0
					for (other = 1; other <= kinds[class]; other++) if ((class, other) in reasons && (!best || times[class, reasons[class, other]] > times[class, reasons[class, best]])) best = other
					reason = reasons[class, best]; delete reasons[class, best]
					printf "    %5d  %s\n           %s\n", times[class, reason], substr(reason, 1, width), examples[class, reason]
				}
				if (kinds[class] > shown) printf "    … %d more reasons\n", kinds[class] - shown
			}
			printf "alike: %d of %d files whole, %d of %d commands before the first difference\n", whole, files, alike, commands
			if (waiting) printf "not compared, Lean not asked yet: %d files\n", waiting
			exit total["worst"] ? 1 : total["no-oracle"] ? 2 : total["refused"] + total["blocked"] + total["failed"] + total["other-error"] ? 3 : 0
		}'
}

MODE=${MODE:-compare} results=
while [ $# -gt 0 ]; do
	case $1 in
		--one) one "$2" "$(part_of "$2" "$3")"; exit ;;
		--summary) summary; exit ;;
		--warm) parts_made; warm; exit ;;
		--lean) MODE=lean; shift ;;
		--results) results=$2; shift 2 ;;
		-*) usage ;;
		*) break ;;
	esac
done
readable "$@"
mapfile -t files < <(realpath "$@")  # wean runs in another folder
export MODE RUNNERS
mkdir -p "$ANSWERS"
parts_made
bash "$HERE/oracle.sh" build || { echo "compare: the oracle does not build" >&2; exit 2; }
[ "$MODE" = lean ] || (cd "$WEAN_PARSER/.." && compiled_once "$WEAN_PARSER/main.wap")
each_file "${files[@]}"
if [ "$MODE" = lean ]; then cut -f 2- "$parts/all"; exit; fi
[ -z "$results" ] || cp "$parts/all" "$results"
summary <"$parts/all"
