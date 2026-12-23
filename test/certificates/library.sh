#!/usr/bin/env bash
# library.sh <number>/<parts> [<module>…]: one part of a certificate for every theorem of Lean's library, of the packages of others and of
# Mathlib (notes/certificates.md). Without modules: all of them.
# Mathlib and its packages stand in data/certificates/mathlib, with the module files that its makers built; nothing of it is compiled here.
# wean's kernel checks each theorem. The records go to data/certificates/<name of the part>/, a file for each module, so a second run goes on
# where the first stopped; at the end they stand packed in data/certificates/<name of the part>.tar.zst.
# The counts go to notes/cloud/results/certificates-<number>-of-<parts>.md.
set -uo pipefail
MATHLIB=https://github.com/leanprover-community/mathlib4.git
MATHLIB_TAG=v4.34.1
MATHLIB_REVISION=d13f23b723b8a846827a245b89c10fc7d3f11612
MODULES=(Init Std Lean Lake Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib)
# what one process may take of the machine
GIGABYTES_EACH=4
CAUSES_SHOWN=40

die() { echo "library.sh: $*" >&2; exit 2; }
[[ ${1:-} =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || { sed -n '2,8p' "$0" | cut -c3- >&2; exit 2; }
number=${BASH_REMATCH[1]} parts=${BASH_REMATCH[2]}
shift
[ $# -eq 0 ] || MODULES=("$@")
tree=$(cd -P "$(dirname "$0")/../.." && pwd -P); cd "$tree" || exit 2
# where the program's sources and its lakefile are
sources=$tree/probes/certificates
ground=$tree/data/certificates mathlib=$tree/data/certificates/mathlib
name=certificates-$number-of-$parts
results=$tree/notes/cloud/results/$name.md
commit=$(git log -1 --format=%h -- wean)
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' wean/lean-toolchain)/bin
cores=$(getconf _NPROCESSORS_ONLN)
memory=$(awk '/MemTotal/ { print int($2 / 1000000) }' /proc/meminfo) || die "only on a Linux box"
runners=$((memory / GIGABYTES_EACH < cores ? memory / GIGABYTES_EACH : cores))

mkdir -p "$ground/$name"
[ -d "$mathlib" ] || git clone -q --depth 1 --branch "$MATHLIB_TAG" "$MATHLIB" "$mathlib" || die "Mathlib cannot be fetched"
[ "$(git -C "$mathlib" rev-parse HEAD)" = "$MATHLIB_REVISION" ] || die "$MATHLIB_TAG is no longer $MATHLIB_REVISION"
# Lean's own lake fetches what Mathlib's makers built, and the few modules of the packages that they did not
inMathlib() { (cd "$mathlib" && PATH=$shipped:$PATH "$@"); }
[ -f "$ground/fetched" ] || { inMathlib lake exe cache get && inMathlib lake build Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph && touch "$ground/fetched"; } >"$ground/fetch.log" 2>&1 ||
	{ tail -n 30 "$ground/fetch.log" >&2; die "the built modules cannot be fetched"; }
modules=$(inMathlib lake env printenv LEAN_PATH) || die "no LEAN_PATH"
(cd "$sources" && "$tree/data/lean/wean/bin/lake" build) >"$ground/build.log" 2>&1 || { tail -n 30 "$ground/build.log" >&2; die "the program was not built"; }
program=$sources/.lake/build/bin/certificates

start=$(date +%s)
running=()
for ((i = 0; i < runners; i++)); do
	(cd "$mathlib" && LEAN_PATH=$modules nice /usr/bin/time -f '%M kB at most, %e s' "$program" write "$ground/$name" --checker "wean $commit" \
		--part $(((number - 1) * runners + i + 1))/$((parts * runners)) "${MODULES[@]}") >"$ground/$name-$i.log" 2>&1 &
	running+=($!)
done
failed=0
for process in "${running[@]}"; do wait "$process" || failed=$((failed + 1)); done
seconds=$(($(date +%s) - start))
tar -C "$ground" -cf - "$name" | zstd -q -19 -T0 -f -o "$ground/$name.tar.zst"
{
	echo "# certificates: ${MODULES[*]}, part $number of $parts"
	echo
	echo "Checked by wean $commit, $(uname -sm), $runners processes, $seconds s, $failed of them failed, $(date '+%F %T')."
	echo
	echo '```'
	"$program" report "$ground/$name" | head -n $((CAUSES_SHOWN + 20))
	for ((i = 0; i < runners; i++)); do echo "process $((i + 1)):"; head -n 1 "$ground/$name-$i.log"; tail -n 3 "$ground/$name-$i.log"; done
	echo "packed: $(wc -c <"$ground/$name.tar.zst") bytes"
	echo "module files: $(find -L "$mathlib" -name '*.olean*' ! -name '*.hash' -printf '%f %s\n' | awk '{ kind = $1; sub(/.*\.olean/, "olean", kind); sum[kind] += $2; n[kind]++ } END { for (kind in sum) printf "%d %s, %d MB; ", n[kind], kind, sum[kind] / 1000000 }')"
	echo '```'
} >"$results.new"
mv "$results.new" "$results"
cat "$results"
[ "$failed" -eq 0 ]
