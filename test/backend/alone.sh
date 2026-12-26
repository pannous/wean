#!/usr/bin/env bash
# test/backend/alone.sh <package> <work folder>: the package that scripts/wasm.sh makes, on a machine that has neither this tree nor an
# installed Lean: a line "✓" or "✗" for each trial, with its seconds. Exit: 0 all right, 1 otherwise.
# The Mac closes the network, the tree, elan's folder and Homebrew to all that runs here, so both folders lie outside of these. On Linux it is
# called in a container without them, which has only this folder, the package and a C compiler (.github/workflows/package.yml).
[ $# -eq 2 ] || { sed -n '2,3p' "$0" >&2; exit 2; }
tests=$(cd "$(dirname "$0")" && pwd)
tree=$(cd "$tests/../.." && pwd)
mkdir -p "$2"
[ -z "$(ls -A "$2")" ] || { echo "alone.sh: $2 is not empty" >&2; exit 2; }
package=$(cd "$1" && pwd) work=$(cd "$2" && pwd)
case $package/$work in "$tree"/* | */"$tree"/*) echo "alone.sh: $package and $work have to be outside $tree" >&2; exit 2 ;; esac
CLOSED=("$tree/wean" "$HOME/.elan")
SYSTEM_PATH=/usr/bin:/bin:/usr/sbin:/sbin
MOST_LINES=60

closing=()
if [ "$(uname)" = Darwin ]; then
	cat >"$work/rules.sb" <<-RULES
		(version 1)(allow default)
		(deny file-read* file-write* (subpath "$tree") (subpath "$HOME/.elan") (subpath "/opt/homebrew") (subpath "/usr/local"))
		(deny network*)
	RULES
	closing=(sandbox-exec -f "$work/rules.sb")
fi
# with what the package brings and what every system has
inside() { env -i HOME="$work" PATH="$package/bin:$SYSTEM_PATH" TMPDIR="$work" "${closing[@]}" "$@"; }
failed=0
trial() { # <text the answer holds> <command>…
	local wanted=$1 answer code begun=$SECONDS
	shift
	answer=$(inside "$@" 2>&1); code=$?
	if [ $code = 0 ] && [[ $answer == *"$wanted"* ]]; then echo "✓ $* ($((SECONDS - begun)) s)"; return; fi
	echo "✗ $* (status $code)"
	tail -n "$MOST_LINES" <<<"$answer" | cut -c1-300
	failed=1
}
for folder in "${CLOSED[@]}"; do
	! inside ls "$folder" >/dev/null 2>&1 || { echo "✗ $folder is open"; failed=1; }
done

mkdir -p "$work/hello"
cp -R "$tests"/{foreign,plugin,image,widths} "$work"
cd "$work/hello" || exit 1
cat >lakefile.toml <<'TOML'
name = "hello"
defaultTargets = ["hello"]
[[lean_exe]]
name = "hello"
root = "Hello"
TOML
cat >Hello.lean <<'LEAN'
def main (names : List String) : IO Unit := IO.println s!"hello {names}"
LEAN
cat >Proof.lean <<'LEAN'
import Std.Tactic.BVDecide
import Lean
theorem and_le (x y : BitVec 16) : (x &&& y).ule x := by bv_decide
theorem t (a b : Nat) (h : a < b) : a + 1 ≤ b := by omega
#print axioms t
#eval (2^64 : Nat)
LEAN
trial "$(sed 's/.*:v//' "$package/lib/wean/wean/lean-toolchain")" lean --version
trial "18446744073709551616" lean Proof.lean
trial "" lake build
trial "hello [world]" ./.lake/build/bin/hello world
trial "" leanchecker Init.Data.Nat.Basic
trial "" leanc --print-cflags
# a module with C of its own, compiled ahead and loaded into lean
cd "$work/foreign" || exit 1
trial "" lake build
trial "" ./.lake/build/bin/run
trial "" lake lean Interpreted.lean
# modules compiled ahead, on each other and on Lake
cd "$work/plugin" || exit 1
trial "" lake build
trial "Registry is entry 4" lake lean Use.lean
trial '.lake some "1.2.3"' lake lean UseLake.lean
trial "13 true seen 6" ./.lake/build/bin/onLean
trial "(13, 7, 42)" lake lean UseSame.lean
# an image of a package's modules, and a file that is read with it: a word of wean's would say that it is not used
cd "$work/image" || exit 1
echo 'import Upper
#eval (upper, Lower.negative)' >Read.lean
trial "" lake build
trial "(42, -1237940039285380274899124224)" lake env lean Read.lean
trial "3 modules" lake env lean --write-image=Upper
trial "(42, -1237940039285380274899124224)" lake env lean Read.lean
trial "" sh -c '! lake env lean Read.lean 2>&1 | grep wean:'
# how wide the addresses of programs are: on Lean as those of lean, else 32 bits, or 64 if the package asks
cd "$work/widths" || exit 1
own=$(inside lean --version | grep -o 'wasm[0-9]*')
trial "" lake build
trial "$own-" lake lean Addresses.lean
trial "$own" ./.lake/build/bin/onLean addresses
trial "wasm32" ./.lake/build/bin/plain addresses
trial "wasm64" ./.lake/build/bin/plainAsks addresses
exit $failed
