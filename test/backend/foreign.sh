#!/usr/bin/env bash
# test/backend/foreign.sh: a package with C of its own (test/backend/foreign), built and run by wean and by Lean.
# So are programs that import Lean.
# Functions on numbers must give what they give Lean, compiled and interpreted; what wean refuses must be named by the call.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
bin=$TREE/data/lean/wean/bin
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$(dirname "$0")/../../wean/lean-toolchain")/bin
made=$TREE/data/lean/programs/foreign
OBJECTS='a function of C on objects of Lean, which wean has only for its own'
MANY='a function of C with more than 8 numbers of a kind'

prepare() { # <who> <folder of the commands>: the package built in a folder of its own
  rm -rf "${made:?}/$1"
  mkdir -p "$made/$1"
  cp "$TREE"/test/backend/foreign/* "$made/$1"
  (cd "$made/$1" && PATH=$2:$PATH lake build) >"$made/$1.log" 2>&1 || { echo "not built by $1:"; tail -n 20 "$made/$1.log"; exit 1; }
}
program() { "$made/$1/.lake/build/bin/$2" "${@:3}" 2>&1; }
compiled() { program "$1" run "${@:2}"; }
interpreted() { (cd "$made/$1" && PATH=$bin:$PATH && { [ "$1" = wean ] || PATH=$shipped:$PATH; } && lake lean "$2" 2>&1); }

checks=0 failed=0
expect() { # <what> <wanted> <given>
  checks=$((checks + 1))
  [ "$2" = "$3" ] && return
  printf 'differs: %s\n%s\n' "$1" "$(diff <(echo "$2") <(echo "$3"))"
  failed=1
}
prepare lean "$shipped" &
prepare wean "$bin"
wait $! || exit 1
expect "the program" "$(compiled lean)" "$(compiled wean)"
# these two with all of Lean, its library found by the command beside them
importing() { PATH=$2:$PATH program "$1" importing a b; echo "exit $?"; }
interpreting() { PATH=$2:$PATH program "$1" interpreting "$made/$1/.lake/build/lib/lean"; }
expect "a program that imports Lean" "$(importing lean "$shipped")" "$(importing wean "$bin")"
expect "what Lean registers" "$(program lean listing)" "$(program wean listing)"
expect "a program that interprets" "$(interpreting lean "$shipped")" "$(interpreting wean "$bin")"
# a program of another wean: only the stamp tells them apart, the first text of the library's index behind the eight bytes of its length
index=$TREE/data/lean/wean/library.index
stamp=$(tail -c +9 "$index" | head -c "$(od -An -tu8 -N8 "$index" | tr -d ' ')")
built=$made/wean/.lake/build
makeStale() { LC_ALL=C perl -pi -e "s/$stamp/'9' x length(\$&)/ge" "$built/bin/importing"; }
import() { importing wean "$bin"; }
anew="wean was made again: linking $built/bin/importing anew"
refused="Error: the program was made on another wean than this one: remove $built/bin/importing and make it again"
fits=$(import)
makeStale
expect "lake build with a program of another wean" "Build completed successfully" "$(cd "$made/wean" && PATH=$bin:$PATH lake build 2>&1 | grep -E 'Built |Build ' | sed 's/ (.*//')"
expect "a program of another wean" "$anew"$'\n'"$fits" "$(import)"
expect "the same program again" "$fits" "$(import)"
makeStale
mv "$built/lib/lean/Importing.olean" "$built/Importing.olean"
expect "a program of another wean whose module is gone" "$anew
uncaught exception: $built/lib/lean/Importing.olean is gone
$refused
exit 134" "$(import)"
mv "$built/Importing.olean" "$built/lib/lean"
expect "the interpreter" "$(interpreted lean Interpreted.lean)" "$(interpreted wean Interpreted.lean)"
expect "a text, compiled" "nobody provides sameText, $OBJECTS" "$(compiled wean text)"
expect "a text, interpreted" "nobody provides sameText, $OBJECTS" "$(interpreted wean Text.lean)"
expect "nine numbers, compiled" "nobody provides nine, $MANY" "$(compiled wean nine)"
expect "nine numbers, interpreted" "nobody provides nine, $MANY" "$(interpreted wean Nine.lean)"
# Lean itself ends here with a segmentation fault
expect "a function that is nowhere" "Could not find native implementation of external declaration 'isNowhere'" "$(interpreted wean Nowhere.lean)"
[ $failed = 0 ] && echo "$checks alike"
exit $failed
