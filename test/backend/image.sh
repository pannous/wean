#!/usr/bin/env bash
# test/backend/image.sh [--narrow]: a package with an image and without one (test/backend/image, notes/package-image.md). A file on it is to
# get Lean's answers in each case, and what an image cannot serve is to be said once.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
package=image
. "$(dirname "$0")/beside.sh"
width=${NARROW:+narrow}
image=.lake/build/lib/lean.${width:-wide}.image
olean=.lake/build/lib/lean

here() { sed -E "s|$made/[a-z]*|HERE|g;s/[0-9]+ MB/N MB/g"; }
use() { within "$1" lake env lean Use.lean | here; }
write() { within wean lake env lean "--write-image=$1" "${@:2}" | here; }
other() { echo "wean: 'HERE/$1' is no longer the file that 'HERE/$2' was made of; such files are read themselves, which takes longer. The image is made anew by lake env lean --write-image=$3"; }
age() { touch -t 200101010000 "$made/wean/$1"; }

prepareBoth
fits=$(use lean)
expect "without an image" "$fits" "$(use wean)"
expect "an image of a package" "wean: HERE/lower/$image: 2 modules, N MB" "$(write Lower)"
expect "with it" "$fits" "$(use wean)"
expect "an image above it has only what that one lacks" "wean: HERE/$image: 1 module, N MB" "$(write Upper)"
expect "with both" "$fits" "$(use wean)"
expect "the same image again" "wean: HERE/$image: 1 module, N MB" "$(write Upper)"
expect "and with both again" "$fits" "$(use wean)"
expect "what is in an image already" "Init and all that it imports are in an image already" "$(write Init)"
expect "an image and a file" "--write-image makes an image and reads no file besides" "$(write Upper Use.lean)"
expect "an image of no module" "unknown module prefix 'Nowhere'" "$(write Nowhere | head -n 1)"

mv "$made/wean" "$made/again"
expect "a package that was moved" "$fits" "$(cd "$made/again" && PATH=$bin:$PATH lake env lean Use.lean 2>&1 | here)"
mv "$made/again" "$made/wean"

age "lower/$olean/Lower.olean"; age "lower/$olean/Lower/Values.olean"
expect "files that are others now are told of once" "$(other "lower/$olean/Lower.olean" "lower/$image" Lower)"$'\n'"$fits" "$(use wean)"
expect "the image is made anew" "wean: HERE/lower/$image: 2 modules, N MB" "$(write Lower)"
expect "with the new one" "$fits" "$(use wean)"

# each made as if the other were not there
rm "$made/wean/$image"
expect "an image alone" "wean: HERE/lower/$image: 2 modules, N MB" "$(write Lower)"
mv "$made/wean/lower/$image" "$made/lower.image"
expect "an image of all" "wean: HERE/$image: 3 modules, N MB" "$(write Upper)"
expect "with that alone" "$fits" "$(use wean)"
mv "$made/lower.image" "$made/wean/lower/$image"
expect "two images for one place" "wean: 'HERE/$image' is not used: 'HERE/lower/$image' has its place in the memory"$'\n'"$fits" "$(use wean)"
rm "$made/wean/lower/$image"
head -c 1000 "$made/wean/$image" >"$made/cut" && mv "$made/cut" "$made/wean/$image"
expect "an image that was cut" "wean: 'HERE/$image' is not used: it is not whole"$'\n'"$fits" "$(use wean)"
echo "no image, but longer than the head of one would be" >"$made/wean/$image"
expect "what is no image" "wean: 'HERE/$image' is not used: it is no image that this wean can use"$'\n'"$fits" "$(use wean)"

# a wean of its own, with one file of the library that has another time
home=$made/home
rm -rf "$home"; mkdir -p "$home/bin" "$home/lib"
ln -s "$place/wean/bin/wean.cwasm" "$place/wean/library.image" "$place/wean/library.index" "$home/" && mv "$home/wean.cwasm" "$home/bin"
sed "s|$bin|$home/bin|g" "$bin/wean" >"$home/bin/wean" && chmod +x "$home/bin/wean"
cp -a "$place/wean/lib/lean" "$home/lib/lean"
ln -s "$place/wean/lib/wean" "$home/lib/wean"
rm "$home/lib/lean/Init.olean" && cp -L "$place/wean/lib/lean/Init.olean" "$home/lib/lean/Init.olean"
library() { echo '#eval 1 + 1' | "$home/bin/wean" --stdin 2>&1 | cut -d ';' -f 1; }
expect "a file of the library that is another now" "wean: '$home/lib/lean/Init.olean' is no longer the file that '$home/library.image' was made of"$'\n'2 "$(library)"
finish
