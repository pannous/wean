#!/usr/bin/env bash
# mathlib.sh <wean> <lean> <work>: `import Mathlib` by wean's lean, without an image of Mathlib and with it, against Lean's: the answers,
# the seconds, and the memory that is a process's own (what is mapped from a file is not). <wean> and <lean> are folders with bin/ of a
# package of wean and of Lean's toolchain, <work> one that is there, for Mathlib with the files that its makers built and for the image:
# 15 GB. On a Mac, whose `time` says the memory (notes/package-image.md).
set -uo pipefail
MATHLIB=https://github.com/leanprover-community/mathlib4.git
MATHLIB_TAG=v4.34.1
MATHLIB_REVISION=d13f23b723b8a846827a245b89c10fc7d3f11612
# the first run of each kind has the files to fetch from the disk
ROUNDS=3
MEGABYTE=1048576

die() { echo "mathlib.sh: $*" >&2; exit 2; }
[ $# -eq 3 ] || { sed -n '2,5p' "$0" | cut -c3- >&2; exit 2; }
[ "$(uname)" = Darwin ] || die "only a Mac's time says what memory is a process's own"
wean=$(cd "$1" && pwd -P) && lean=$(cd "$2" && pwd -P) && work=$(cd "$3" && pwd -P) || exit 2
mathlib=$work/mathlib
failed=0

[ -d "$mathlib" ] || git -c advice.detachedHead=false clone -q --depth 1 --branch "$MATHLIB_TAG" "$MATHLIB" "$mathlib" || die "Mathlib cannot be fetched"
[ "$(git -C "$mathlib" rev-parse HEAD)" = "$MATHLIB_REVISION" ] || die "$MATHLIB_TAG is no longer $MATHLIB_REVISION"
cd "$mathlib" || exit 2
PATH=$lean/bin:$PATH lake exe cache get >"$work/fetch.log" 2>&1 || { tail -n 30 "$work/fetch.log" >&2; die "the built modules cannot be fetched"; }

echo 'import Mathlib' >"$work/Alone.lean"
# the last one is false, and to be refused
cat >"$work/Proofs.lean" <<'LEAN'
import Mathlib
theorem square (a b : ℝ) : (a + b) ^ 2 = a ^ 2 + 2 * a * b + b ^ 2 := by ring
theorem prime (n : ℕ) : ∃ p, n ≤ p ∧ p.Prime := by exact?
#print axioms square
#print axioms prime
theorem wrong : (2 : ℝ) + 2 = 5 := by norm_num
LEAN

# <name of the run> <folder with bin/> <argument of lean>…: its answer and exit status to <name>.out, and a line with what it took
measured() {
	local name=$1 bin=$2/bin status
	shift 2
	PATH=$bin:$PATH /usr/bin/time -l -o "$work/$name.time" lake env lean "$@" >"$work/$name.out" 2>&1
	status=$?
	echo "exit status $status" >>"$work/$name.out"
	awk -v name="$name" -v status="$status" -v megabyte=$MEGABYTE '
		$2 == "real" { seconds = $1 }
		/maximum resident set size/ { resident = $1 }
		/peak memory footprint/ { own = $1 }
		END { printf "%-26s %7.1f s %6d MB of its own %6d MB resident, exit status %d\n", name, seconds, own / megabyte, resident / megabyte, status }' "$work/$name.time"
}
rounds() { # <kind> <folder with bin/>
	local kind=$1 file round
	for file in Alone Proofs; do
		for ((round = 1; round <= ROUNDS; round++)); do
			measured "$kind-$file-$round" "$2" "$work/$file.lean"
			[ "$kind" = lean ] || judged "$kind-$file-$round" "lean-$file-1"
		done
	done
}
judged() { # <run> <run of Lean>
	if cmp -s "$work/$1.out" "$work/$2.out"; then echo "✓ $1 answers as Lean"
	else failed=1; echo "✗ $1 answers otherwise than Lean"; diff "$work/$2.out" "$work/$1.out"; fi
}

rounds lean "$lean"
cat "$work/lean-Proofs-1.out"
rounds without-image "$wean"
measured write-image "$wean" --write-image=Mathlib
cat "$work/write-image.out"
image=$mathlib/.lake/build/lib/lean.wide.image
if [ -f "$image" ]; then
	ls -l "$image"
	rounds with-image "$wean"
else failed=1; echo "✗ there is no $image"; fi
exit $failed
