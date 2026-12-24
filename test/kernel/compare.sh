#!/usr/bin/env bash
# test/kernel/compare.sh: wean's kernel against Lean's own (oracle.sh), declaration by declaration.
#   compare.sh [--results <file.tsv>] <file.ndjson>…   both on each file; a summary, the worst first
#   compare.sh --lean <file.ndjson>…                   only Lean's verdicts, a line each: file, tab, verdict
# Only the verdict's word counts. Lean's are kept in data/oracle/verdicts by the hash of file and oracle.
# Exit: 1 wean accepts what Lean does not, 2 Lean could not be asked, 3 any other difference, 0 all alike.
# WEAN_KERNEL: the folder of the kernel to run (default kernel/): one with a main.wap, or wean/, whose
# Kernel/Main.lean the scripts/wasm.sh beside that folder makes a program of. COMPARE_SECONDS: wean's time for one file.
set -uo pipefail
NAMES_SHOWN=${NAMES_SHOWN:-10}
VERDICT_WIDTH=100
SAID_BYTES=2000
LEAN_SECONDS=${LEAN_SECONDS:-1200}
COMPARE_SECONDS=${COMPARE_SECONDS:-60}
source "$(dirname "$0")/../beside_lean.sh"
VERDICTS=$TREE/data/oracle/verdicts
export WEAN_KERNEL=${WEAN_KERNEL:-$TREE/kernel} COMPARE_SECONDS LEAN_SECONDS
WEAN_KERNEL=${WEAN_KERNEL%/}
in_lean() { [ -f "$WEAN_KERNEL/Kernel/Main.lean" ]; }
if in_lean; then
	kernel_tree=$(cd -P "$WEAN_KERNEL/.." && pwd -P)
	kernel=("$kernel_tree/data/lean/programs/kernel")
else 
	kernel=("$SEED" "$WEAN_KERNEL/main.wap")
fi

# kernel_compiled: once, before its runs start side by side
kernel_compiled() {
	if in_lean; then
		nice -n 19 bash "$kernel_tree/scripts/wasm.sh" kernel >&2 || { echo "compare: $WEAN_KERNEL does not build" >&2; exit 2; }
	else compiled_once "$WEAN_KERNEL/main.wap"; fi
}

# lean_verdicts <file>: the path of the kept verdicts, made first where there are none
lean_verdicts() {
	local hash kept fresh
	hash=$(cat "$HERE/oracle.sh" "$HERE/Oracle.lean" "$1" | sha256sum | cut -d' ' -f1)
	kept=$VERDICTS/$hash.txt
	if [ ! -f "$kept" ]; then
		fresh=$kept.$$
		timeout --foreground "$LEAN_SECONDS" nice -n 19 bash "$HERE/oracle.sh" judge "$1" >"$fresh" 2>"$fresh.err" ||
			{ echo "the oracle ended with $?: $(tail -n 1 "$fresh.err")" >&2; rm -f "$fresh" "$fresh.err"; return 1; }
		rm -f "$fresh.err"; mv "$fresh" "$kept"
	fi
	echo "$kept"
}

# one_line <file>: all that a run said before it failed, for the cause may stand before the last line
one_line() { tail -c "$SAID_BYTES" "$1" | tr -s '\t\n\\' ' '; }

# one <file> <part>: the file's rows, tab separated: class, file, name, Lean's line, wean's line. The class alike has
# a count for its name
one() {
	local file=$1 part=$2 lean status=0
	lean=$(lean_verdicts "$file" 2>"$part.err") || { printf 'no-oracle\t%s\t\t%s\t\n' "$file" "$(cat "$part.err")" >"$part.rows"; return; }
	if [ "$MODE" = lean ]; then awk -v file="$file" '{ print file "\t" $0 }' "$lean" >"$part.rows"; return; fi
	timeout --foreground "$COMPARE_SECONDS" nice -n 19 "${kernel[@]}" "$file" >"$part.wean" 2>"$part.err" || status=$?
	LC_ALL=C awk -v file="$file" -v status="$status" -v seconds="$COMPARE_SECONDS" -v said="$(one_line "$part.err")" '
		# how much a verdict grants: what differs from the file is still a declaration the kernel took
		BEGIN { rank["refused"] = rank["unreadable"] = rank["missing"] = 0; rank["differs"] = 1; rank["accepted"] = 2 }
		# the name up to the first ": " outside «…», which quotes the parts of a name that need it
		function named(line, has_reason,   at, rest, quoted) {
			if (!has_reason) return line
			for (at = 1; at <= length(line); at++) {
				rest = substr(line, at, 2)
				if (rest == "\302\253") quoted = 1
				else if (rest == "\302\273") quoted = 0
				else if (rest == ": " && !quoted) return substr(line, 1, at - 1)
			}
			return line
		}
		# sets word and key; a name declared again is told apart by its count
		function read_verdict(times) {
			if (sub(/^gave up /, "")) word = "gave up"
			else if (/^unreadable:/) { word = "unreadable"; key = "(the rest of the file)"; return 1 }
			else if (match($0, /^(accepted|refused|differs) /)) { word = substr($0, 1, RLENGTH - 1); $0 = substr($0, RLENGTH + 1) }
			else return 0
			key = named($0, word != "accepted")
			if (++times[key] > 1) key = key " (" times[key] ")"
			return 1
		}
		function row(class, name) { print class "\t" file "\t" name "\t" lean_line[name] "\t" wean_line[name] }
		/^$/ { next }
		{ gsub(/\t/, " "); line = $0 }
		FILENAME == ARGV[1] {
			if (read_verdict(lean_times)) { order[++count] = key; lean[key] = word; lean_line[key] = line } else noise[line] = 1
			next
		}
		# what wean says beside its verdict
		/^warning / { next }
		!read_verdict(wean_times) { if (!(line in noise)) { strange++; strange_line = line }; next }
		{ if (!(key in lean)) { order[++count] = key; lean[key] = "missing" }; wean[key] = word; wean_line[key] = line }
		END {
			if (status + 0) {
				wean_line["(run)"] = (status == 124 ? "over " seconds " s" : "status " status) ": " said
				row("failed", "(run)")
			}
			if (strange) { wean_line["(output)"] = strange " lines are no verdict: " strange_line; row("failed", "(output)") }
			for (at = 1; at <= count; at++) {
				name = order[at]; theirs = lean[name]; ours = name in wean ? wean[name] : "missing"
				if (ours == theirs) alike++
				else if (ours == "gave up") row("gave-up", name)
				else if (rank[ours] > rank[theirs]) row("worst", name)
				else if (ours == "missing" || theirs == "missing" || rank[ours] == rank[theirs]) row("missing", name)
				else row("stricter", name)
			}
			print "alike\t" file "\t" alike + 0 "\t\t"
		}' "$lean" "$part.wean" >"$part.rows"
	rm -f "$part.wean" "$part.err"
}

# summary: the rows on stdin counted: the first names of the worst class, for every other class wean's reasons, the most
# frequent first, each with its shortest name and file
summary() {
	awk -F '\t' -v shown="$NAMES_SHOWN" -v width="$VERDICT_WIDTH" -v tree="$TREE/" '
		BEGIN {
			title["worst"] = "WORST: wean accepts, Lean does not"; title["stricter"] = "wean refuses, Lean accepts"
			title["gave-up"] = "wean gave up"; title["missing"] = "missing on one side"
			title["failed"] = "failed runs of wean"; title["no-oracle"] = "Lean could not be asked"
			classes = split("worst stricter gave-up failed missing no-oracle", class_at, " ")
		}
		$1 == "alike" { alike += $3; files++; next }
		{ total[$1]++; sub("^" tree, "", $2) }
		$1 == "no-oracle" { files++ }
		$1 == "worst" {
			if (total[$1] <= shown) said = said "    " $3 "  [" $2 "]  Lean: " ($4 == "" ? "-" : substr($4, 1, width)) " | wean: " ($5 == "" ? "-" : substr($5, 1, width)) "\n"
			next
		}
		{
			reason = $1 == "no-oracle" || $5 == "" ? $4 : $5
			at = index(reason, $3 ": ")
			if ($3 != "" && at) reason = substr(reason, 1, at - 1) substr(reason, at + length($3) + 2)
			sub(/unknown constant .*/, "unknown constant", reason)  # mostly one that was refused before
			if (!(($1, reason) in times)) reasons[$1, ++kinds[$1]] = reason
			times[$1, reason]++
			example = $3 "  [" $2 "]"
			if (!(($1, reason) in examples) || length(example) < length(examples[$1, reason])) examples[$1, reason] = example
		}
		END {
			for (at = 1; at <= classes; at++) {
				class = class_at[at]
				if (class != "worst" && !total[class]) continue
				printf "%s: %d\n", title[class], total[class]
				if (class == "worst") { printf "%s", said; if (total[class] > shown) printf "    … %d more\n", total[class] - shown; continue }
				for (number = 1; number <= kinds[class] && number <= shown; number++) {
					best = 0
					for (other = 1; other <= kinds[class]; other++) if ((class, other) in reasons && (!best || times[class, reasons[class, other]] > times[class, reasons[class, best]])) best = other
					reason = reasons[class, best]; delete reasons[class, best]
					printf "    %5d  %s\n           %s\n", times[class, reason], (class == "failed" ? reason : substr(reason, 1, width)), examples[class, reason]
				}
				if (kinds[class] > shown) printf "    … %d more reasons\n", kinds[class] - shown
			}
			printf "alike: %d declarations, %d files\n", alike, files
			exit total["worst"] ? 1 : total["no-oracle"] ? 2 : total["stricter"] + total["gave-up"] + total["missing"] + total["failed"] ? 3 : 0
		}'
}

MODE=${MODE:-compare} results=
while [ $# -gt 0 ]; do
	case $1 in
		--one) one "$2" "$(part_of "$2" "$3")"; exit ;;
		--summary) summary; exit ;;
		--lean) MODE=lean; shift ;;
		--results) results=$2; shift 2 ;;
		-*) usage ;;
		*) break ;;
	esac
done
readable "$@"
export MODE
mkdir -p "$VERDICTS"
parts_made
# the oracle is built once, before its runs start side by side
bash "$HERE/oracle.sh" judge || { echo "compare: the oracle does not build" >&2; exit 2; }
[ "$MODE" = lean ] || kernel_compiled
each_file "$@"
if [ "$MODE" = lean ]; then cat "$parts/all"; exit; fi
[ -z "$results" ] || cp "$parts/all" "$results"
summary <"$parts/all"
