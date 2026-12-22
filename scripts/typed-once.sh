#!/usr/bin/env bash
# The check that the program is typed once (notes/audit/one-elaborator.md §4, probe P1): a copy of the tree whose typing
# (typed_form) and kernel reading (term_of) name each node they visit verifies the programs given (`wap verify`'s door,
# each law read by the kernel); it reports how many sites term_of walks that typing visited already, and the visits per
# such site. Done when term_of walks nothing: each node's term is the TERM fact typing wrote.
#   scripts/typed-once.sh [--at <commit>] [program.wap ...]     (default: HEAD; LAWS below, laws over nat proved by refl and computed)
#   scripts/typed-once.sh --sites ...   also lists each site term_of walks, with its source
set -o pipefail
# the whole measure runs in one job slot of the measuring class, its compiler build in it too (scripts/job-slot.sh --measure)
[ -n "${JOB_SLOT_HELD:-}" ] || exec "$(dirname "${BASH_SOURCE[0]}")/job-slot.sh" --measure bash "${BASH_SOURCE[0]}" "$@"
tree="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# each run in a folder of its own, so runs side by side from one checkout never write each other's copy or door
mkdir -p "$tree/data/one-elaborator" && probe=$(mktemp -d "$tree/data/one-elaborator/run.XXXXXX") || exit 2
trap 'rm -rf "$probe"' EXIT
copy="$probe/tree"
LAWS='twice(n: nat) as nat := n + n
law four_refl: Equal(nat, 2 + 2, 4) := Equal.refl(nat, 4)
law add_zero_right(n: nat): Equal(nat, n + 0, n)
law twice_two: Equal(nat, twice(2), 4) := Equal.refl(nat, 4)
law twice_sum(n: nat): Equal(nat, twice(n), n + n)'
TYPING_FILE=wap/core/analyze/types.wap
READING_FILE=wap/core/analyze/terms.wap
VERIFY_DOOR=wap/prove/verify.wap

at=HEAD
sites=no
while [ $# -gt 0 ]; do
	case "$1" in -h|--help) sed -n 2,7p "$0" | cut -c3-; exit 0 ;; --at) at="$2"; shift 2 ;; --sites) sites=yes; shift ;; -*) echo "unknown option $1 (--help)" >&2; exit 2 ;; *) break ;; esac
done
git -C "$tree" rev-parse -q --verify "$at^{commit}" > /dev/null || { echo "no commit $at" >&2; exit 2; }
programs=("$@")
if [ ${#programs[@]} -eq 0 ]; then mkdir -p "$probe" && printf '%s\n' "$LAWS" > "$probe/laws.wap" && programs=("$probe/laws.wap"); fi
for program in "${programs[@]}"; do [ -f "$program" ] || { echo "no program at $program" >&2; exit 2; }; done

# the tree as committed, its two visitors renamed and wrapped by one that names the node on stderr
rm -rf "$copy" && mkdir -p "$copy" && git -C "$tree" archive "$at" | tar -x -C "$copy" || exit 1
python3 - "$copy" "$TYPING_FILE" "$READING_FILE" <<'EOF' || exit 1
import pathlib, sys
copy, typing, reading = sys.argv[1:]
site = '${file_of(n) ?? ""}:${line_of(n)}:${column_of(n)}'
def wrapped(file, head, inner, visit):
    path = pathlib.Path(copy, file); source = path.read_text()
    if not source.count("\n" + head) == 1: sys.exit(f"{file}: no single definition starting {head!r}")
    path.write_text(source.replace("\n" + head, "\n" + visit + "\n" + head.replace(head.split("(")[0], inner, 1), 1))
wrapped(typing, "typed_form(n: Node, s: TypingState, f: TypeFrame, expected: Term?) as Node :=", "typed_form_visited",
    'typed_form(n: Node, s: TypingState, f: TypeFrame, expected: Term?) as Node := { eprint("TYPED ' + site + '"); typed_form_visited(n, s, f, expected) }')
wrapped(reading, "term_of(n: Node, x: Entering) as Term? :=", "term_of_visited",
    'term_of(n: Node, x: Entering) as Term? := { if fact_of(n, TERM) == ø { eprint("WALKED ' + site + '\\t${text(n)}") }; term_of_visited(n, x) }')
EOF
# the copy's compiler and its verify door (test/wap/scripted.wap verified)
source "$copy/test/wap/compile.sh"
# compile.sh's own trap removes its stage, which lies in the run's folder: removing the folder removes both
trap 'rm -rf "$probe"' EXIT
door="$probe/verify.wasm"
$wap "$compiler" "$copy/$VERIFY_DOOR" "$door" > "$probe/door.log" 2>&1 || { echo "the verify door does not compile:"; tail -5 "$probe/door.log"; exit 1; }
for program in "${programs[@]}"; do
	name=$(basename "$program" .wap)
	$wap "$door" --tree "$copy" "$program" > "$probe/$name.visits" 2>&1
	grep -v "^TYPED \|^WALKED " "$probe/$name.visits" | cut -c1-200
	python3 - "$probe/$name.visits" "$name" "$sites" <<'EOF'
import collections, sys
typed, walked, texts = collections.Counter(), collections.Counter(), {}
for line in open(sys.argv[1], errors="replace"):
    kind, _, site = line.strip().partition(" ")
    site, _, read = site.partition("\t")
    if kind == "TYPED": typed[site] += 1
    elif kind == "WALKED": walked[site] += 1; texts[site] = read
twice = [site for site in walked if site in typed]
visits = sum(typed[site] + walked[site] for site in twice)
ratio = visits / len(twice) if twice else 1.0
if sys.argv[3] == "yes":
    for site, count in walked.most_common():
        file, line, column = site.rsplit(":", 2)
        source = open(file, errors="replace").read().split("\n")[int(line) - 1][int(column) - 1:].strip() if file else "(a node with no file: one a stage made)"
        print(f"  {count} walked {site}: {source[:60]}")
open(sys.argv[1].replace(".visits", ".walked"), "w").writelines(f"{site}\t{walked[site]}\t{texts[site][:120]}\n" for site in sorted(walked))
print(f"{sys.argv[2]}: {len(typed)} sites typed, {len(walked)} walked by term_of, {len(twice)} typed twice; {ratio:.2f} visits per site typed twice")
EOF
done
