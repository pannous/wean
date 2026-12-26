#!/usr/bin/env bash
# test/backend/widths.sh [--narrow]: how wide the addresses of a program are, for each kind of program (test/backend/widths, notes/address-width.md):
# lean, lake and their tools, what lean loads, a program that imports Lean, and one that does not; what a package asks for, and what is
# said if it cannot have that. Lean builds the package too, and the programs answer as Lean's.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
package=widths
. "$(dirname "$0")/beside.sh"
case $(uname) in Darwin) ending=dylib ;; *) ending=so ;; esac
WIDE=wasm64 SMALL=wasm32
own=$WIDE ownBits=64 otherBits=32 row=wide otherRow=narrow
[ ${#NARROW[@]} -eq 0 ] || own=$SMALL ownBits=32 otherBits=64 row=narrow otherRow=wide
loaded=.lake/build/lib/lean/widths_Loaded.$ending

addressesOf() { "$built/bin/$1" addresses 2>&1; }
# what is said at a link, without the folder
linked() { within wean lake build "$1" | grep -o 'wean: .*' | sed "s|$made/[a-z]*|HERE|g"; }
against() { echo "wean: HERE/$1 has addresses of $ownBits bits, not of $otherBits as it asks: it stands on Lean's own library, which this wean has compiled for $ownBits"; }

prepareBoth
for name in plain plainAsks onLean onLeanAsks; do expect "what $name computes" "$("$made/lean/.lake/build/bin/$name")" "$("$built/bin/$name" 2>&1)"; done
expect "what lean computes with a compiled module" "$(within lean lake lean Use.lean)" "$(within wean lake lean Use.lean)"

expect "lean, and a module that it loads compiled" "$own"$'\n'"$own-unknown-wasi" "$(within wean lake lean Addresses.lean)"
expect "the module's library says so" "width	$row" "$(LC_ALL=C grep -a '^width	' "$made/wean/$loaded")"
expect "lake" "$own-unknown-wasi" "$(within wean lake run addresses)"
expect "a program that imports Lean" "$own" "$(addressesOf onLean)"
expect "a program that imports Lean and asks for 64 bits" "$own" "$(addressesOf onLeanAsks)"
expect "any other program" "$SMALL" "$(addressesOf plain)"
expect "one that asks for 64 bits" "$WIDE" "$(addressesOf plainAsks)"
# the tools hold nothing that could be asked: they stand on lean, whose functions they import by its stamp
stamp=$(tail -c +9 "$place/wean/library.index" | head -c "$(od -An -tu8 -N8 "$place/wean/library.index" | tr -d ' ')")
expect "the stamp of lean" "$own" "$(case $stamp in wide-*) echo $WIDE ;; *) echo $SMALL ;; esac)"
for tool in lake leanchecker leanir leanc; do expect "$tool stands on lean" "$stamp" "$(LC_ALL=C grep -aoFm1 "$stamp" "$bin/$tool.cwasm" | head -n 1)"; done

expect "a program that asks for 32 bits is linked in silence" "" "$(linked plainAsksNarrow)"
expect "and has them" "$SMALL" "$(addressesOf plainAsksNarrow)"
if [ $own = $WIDE ]; then
  expect "a program on Lean that asks for the other width" "$(against .lake/build/bin/onLeanAsksNarrow)" "$(linked onLeanAsksNarrow)"
  expect "it has that of lean" "$own" "$(addressesOf onLeanAsksNarrow)"
  expect "a library that asks for the other width" "$(against .lake/build/lib/libwidths_Asking.$ending)" "$(linked Asking:shared)"
else
  rm "$built/bin/onLeanAsks"
  expect "a program on Lean that asks for the other width" "$(against .lake/build/bin/onLeanAsks)" "$(linked onLeanAsks)"
fi
# as if a wean of the other width had made it
fits=$(within wean lake env lean "--load-dynlib=$loaded" Use.lean)
LC_ALL=C perl -pi -e "s/^width\t$row\$/width\t$otherRow/" "$made/wean/$loaded"
expect "a library of a wean of the other width" "wean was made again: linking $made/wean/$loaded anew"$'\n'"$fits" "$(within wean lake env lean "--load-dynlib=$loaded" Use.lean)"
expect "the same library again" "$fits" "$(within wean lake env lean "--load-dynlib=$loaded" Use.lean)"
finish
