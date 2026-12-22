#!/usr/bin/env bash
# scripts/progress.sh: how far wean is with Lean's own .lean files (AGENTS.md "Build and test"), from the reports of the
# comparisons in notes/cloud/results (test/part.sh): for each kind of comparison and its folders the files there are, those
# compared, and those alike; `not one commit` where its parts were compared at different ones.
#   kernel   the module's declarations, each with Lean's verdict      parser   the file's syntax trees
#   library  the module compiled, its files byte for byte as shipped  read     the test elaborated or run, its whole output
# Of comparisons of the same folders dealt out differently the newest counts.
set -euo pipefail
cd "$(dirname "$0")/../notes/cloud/results"
awk '
	FNR == 1 {
		split($0, title, ", part "); subject = title[1]; sub(/^# /, "", subject)
		parts = title[2]; sub(/.* of /, "", parts); sub(/ *$/, "", parts)
		dealt = subject "\t" parts; subjectOf[dealt] = subject; counting = 0
	}
	/^Commit / {
		commit = $2; sub(/,$/, "", commit)
		if (!(dealt in commits)) commits[dealt] = commit
		else if (commits[dealt] != commit) commits[dealt] = "not one commit"
		match($0, /[0-9]+ of [0-9]+ files, [-0-9]+ [:0-9]+/)
		split(substr($0, RSTART, RLENGTH), said, /,? /)
		compared[dealt] += said[1]; files[dealt] += said[3]
		if (said[5] " " said[6] > at[dealt]) at[dealt] = said[5] " " said[6]
	}
	/^```/ { counting = !counting && !(FILENAME in counted); counted[FILENAME] }
	counting && /^WORST: wean accepts/ { worst += $NF }
	counting && /^alike: [0-9]+ declarations/ { alike[dealt] += $4; declarations += $2 }
	counting && /^alike: [0-9]+ of/ { alike[dealt] += $2 }
	counting && $2 == "alike" && $1 ~ /^[0-9]+$/ { alike[dealt] += $1 }
	END {
		for (dealt in at) if (!(subjectOf[dealt] in newest) || at[dealt] > at[newest[subjectOf[dealt]]]) newest[subjectOf[dealt]] = dealt
		printf "%-66s %6s %9s %6s  %s\n", "", "files", "compared", "alike", "commit"
		for (subject in newest) { dealt = newest[subject]
			printf "%-66s %6d %9d %6d  %s\n", subject, files[dealt], compared[dealt], alike[dealt], commits[dealt] | "sort" }
		close("sort")
		printf "\nkernel: %d declarations with the verdict of Lean; %d that wean accepts and Lean refuses\n", declarations, worst
	}' ./*.md
