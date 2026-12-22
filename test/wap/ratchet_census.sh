#!/usr/bin/env bash
# The road to self-build as a ratchet: scripts/wap-census.warp over all of wap's
# source counts the files wap types whole, which may not drop below the floor here, and the functions it does not type
# alone, which may not rise above the ceiling: deleting a function never trips it, a function losing its typing does
# (warp-simplifier, 2026-11-19). Move both by hand when the census's total line shows better. The compiler's own source stays fully typed (dynamic
# typing, any, is for programs; user decision via warp-lead, 2026-11-18): no place of it is typed any, outside the
# types, the language programs get.
# Run it with bash test/wap/ratchet_census.sh [--compiler <module>] (or test/wap/run.sh --wait test/wap/ratchet_census.sh, never in run.sh's
# default set: about 6 min more); its modules run on the native wap on PATH
# the theory's files typed whole, the floor: the kernel and the types module, the vocabulary proofs mention (notes/coc-plan.md "In
# short", user 2026-11-30); a types file is no program but every program's library, whole when each of its functions is
# typed. The other files typed whole are reported, not gated: the rest of the compiler is plainly typed.
THEORY_FILES=(wap/kernel/ wap/types/)
FILES_TYPED_WHOLE=42
FUNCTIONS_UNTYPED=0
# wap's size, the nodes its reader makes of its source (scripts/wap-size.warp), may not rise above the ceiling: only a
# real simplification lowers it
SIZE_NODES=317267
# the function instances of the theory's files the kernel holds as definitions, their bodies terms it checked
# (notes/coc-t5.md T5a): only more may come; the rest of wap's source is reported in the total, not gated
DEFINED_INSTANCES=361
# the enums of the theory's files the kernel holds as inductive blocks, their cases its constructors
# (core/analyze/inductives.wap): only more may come; wap's others are reported, each counted by why
DEFINED_ENUMS=10
# the term maker's meters over every function typed (wap/core/stage.wap): each 0, every node read holds its term
METERS_SETTLED="walked 0, rejected 0, empty roots 0, by effect 0"
# the refusals of wap's own source known red, each by its place and the card that turns it green; any other refusal
# of reading, lowering or binding fails the check
KNOWN_REFUSALS=(
	"wap/types/quotients.wap line 17:73" # card census-quotients: quotient.of, read by untyped-claims' Q1 reading
	"wap/types/quotients.wap line 21:6"  # card census-quotients: a proposition's `for a: A` binder, the same
)

source "$(dirname "$0")/compile.sh"
root="$(cd -P "$(dirname "$0")/../.." && pwd -P)"
# a merge not yet committed lists each conflicted file once per side, which counts it three times: refuse
unmerged=$(cd "$root" && git -c core.quotepath=off ls-files --unmerged 'wap/*.wap' | cut -f2 | sort -u)
[ -z "$unmerged" ] || { echo "✗ census: commit the merge first, these files are unmerged: $unmerged"; exit 1; }

# one census of every file, in one process: the files share their modules and their typing (scripts/wap-census.warp),
# compiled by the compiler under test (--compiler <module>, or wap's source run by the old compiler), and run from the
# tree's root, where it reads wap/ and notes/
report="$stage/census.out"
census="$stage/wap-census.wasm"
# the compiler's source finds its standard modules (`use foreign`) beside the census, as beside a compiler
wap_beside_copied "$root" "$stage" || exit 1
(cd "$root" && $wap "$compiler" scripts/wap-census.warp "$census" >"$report" 2>&1 &&
	scripts/job-slot.sh --measure $wap "$census" $(compiler_sources) >"$report" 2>&1)
total=$(grep '^total' "$report" | cut -f2)
# a census that stopped before its total line says what stopped it
[ -n "$total" ] || { echo "the census stopped without its total line, its last lines:"; tail -n 20 "$report"; }
# the typed functions the compile's kernel environment holds as assumptions, shown beside the total
assumed=$(grep '^assumed' "$report" | cut -f2)
measure="$stage/wap-size.wasm"
size=$(cd "$root" && $wap "$compiler" scripts/wap-size.warp "$measure" 2>&1 && $wap "$measure" $(compiler_sources) | sed -n 's/^total\t//p')
# a theory file is whole when typed whole, or, a library file, when each of its functions is typed
whole=$(awk -v files="${THEORY_FILES[*]}" 'BEGIN { split(files, theory, " ") }
	/^== / { file = $2; gated = 0; for (i in theory) if (index(file, theory[i]) == 1) gated = 1 }
	gated && /^ok\t/ && /typed: yes/ { whole++ }
	gated && /^ok\t/ && /as every program.s library/ { library[file] = 1 }
	gated && library[file] && /^functions\ttyped / { split($0, w, /[ \t]+/); if (w[3] == w[5]) whole++ }
	END { print whole + 0 }' "$report")
# the census's lines of a kind, `defined_in` or `enum_in`, whose file is one of the theory's, counted
in_theory() { grep "^$1	" "$report" | cut -f2 | grep -cE "^($(IFS='|'; echo "${THEORY_FILES[*]}"))"; }
counted=$(echo "$total" | sed -n 's/.*files typed whole, \([0-9]*\) of \([0-9]*\) functions typed.*/\2 - \1/p')
untyped=$([ -n "$counted" ] && echo $(($counted)))
defined=$(in_theory defined_in)
# the enums the kernel holds defined and assumed, by why
enums=$(grep '^enums' "$report" | cut -f2)
enums_defined=$(in_theory enum_in)
# the places typed any in the compiler's own files: the types module's are the language's dynamic words for programs,
# `show(x: any)`, a Node's `Data(value: any)`
compiler_anys=$(awk '/^== /{ file = $2 } /as every program.s library/ { library[file] = 1 } /^any\t/ && !(file in library) { print file ": " substr($0, 5) }' "$report")
at_most() { [ -n "$1" ] && [ "$1" -le "$2" ] && echo yes || echo "${1:-no total line} > $2"; }
at_least() { [ -n "$1" ] && [ "$1" -ge "$2" ] && echo yes || echo "${1:-no total line} < $2"; }
# the census's refusals of reading, lowering or binding wap's own source at no place KNOWN_REFUSALS names
unknown_refusals() { grep -E '^(read|lower|bind)	' "$report" | grep -vF -f <(printf '%s:\n' "${KNOWN_REFUSALS[@]}"); }

# the measures the floors are moved to by hand
echo "measured: theory files typed whole $whole, instances defined $defined, enums defined $enums_defined"
meters=$(grep '^meters' "$report" | cut -f2)
echo "meters: $meters"
check "every node the term maker reads holds its term" "$meters" "$METERS_SETTLED"
check "the theory's files typed whole stay at least $FILES_TYPED_WHOLE ($total; $assumed)" "$(at_least "$whole" $FILES_TYPED_WHOLE)" "yes"
check "the functions wap does not type alone stay at most $FUNCTIONS_UNTYPED" "$(at_most "$untyped" $FUNCTIONS_UNTYPED)" "yes"
check "wap's size stays at most $SIZE_NODES nodes" "$(at_most "$size" $SIZE_NODES)" "yes"
check "the theory's function instances the kernel holds defined stay at least $DEFINED_INSTANCES" "$(at_least "$defined" $DEFINED_INSTANCES)" "yes"
check "the theory's enums the kernel holds as blocks stay at least $DEFINED_ENUMS ($enums)" "$(at_least "$enums_defined" $DEFINED_ENUMS)" "yes"
check "wap reads, lowers and binds its own source" "$(if [ -n "$total" ]; then unknown_refusals; else echo "no total line"; fi)" ""
check "no place of the compiler's own source is typed any" "$( [ -n "$total" ] && echo "$compiler_anys" || echo "no total line")" ""
exit $((failures > 0))
