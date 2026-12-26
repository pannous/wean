#!/usr/bin/env bash
# test/backend/foreign.sh [--narrow]: a package with C of its own (test/backend/foreign), built and run by wean and by Lean.
# So are programs that import Lean.
# Functions on numbers must give what they give Lean, compiled and interpreted; what wean refuses must be named by the call.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
package=foreign
. "$(dirname "$0")/beside.sh"
OBJECTS='a function of C on objects of Lean, which wean has only for its own'
MANY='a function of C with more than 8 numbers of a kind'

program() { "$made/$1/.lake/build/bin/$2" "${@:3}" 2>&1; }
compiled() { program "$1" run "${@:2}"; }
interpreted() { within "$1" lake lean "$2"; }

prepareBoth
expect "the program" "$(compiled lean)" "$(compiled wean)"
# these two with all of Lean, its library found by the command beside them
importing() { PATH=$2:$PATH program "$1" importing a b; echo "exit $?"; }
interpreting() { PATH=$2:$PATH program "$1" interpreting "$made/$1/.lake/build/lib/lean"; }
expect "a program that imports Lean" "$(importing lean "$shipped")" "$(importing wean "$bin")"
for name in compiling addressing; do expect "code for the compiler alone, $name" "$(program lean $name)" "$(program wean $name)"; done
expect "what Lean registers" "$(program lean listing)" "$(program wean listing)"
expect "a program that interprets" "$(interpreting lean "$shipped")" "$(interpreting wean "$bin")"
import() { importing wean "$bin"; }
anew="wean was made again: linking $built/bin/importing anew"
refused="Error: the program was made on another wean than this one: remove $built/bin/importing and make it again"
fits=$(import)
makeStale "$built/bin/importing"
expect "lake build with a program of another wean" "Build completed successfully" "$(rebuilt wean)"
expect "a program of another wean" "$anew"$'\n'"$fits" "$(import)"
expect "the same program again" "$fits" "$(import)"
makeStale "$built/bin/importing"
mv "$built/lib/lean/Importing.olean" "$built/Importing.olean"
expect "a program of another wean whose module is gone" "$anew
uncaught exception: $built/lib/lean/Importing.olean is gone
$refused
exit 134" "$(import)"
# such as one for another processor; the reason is in the words of wasmtime, which differ from system to system
head -c 100000 "$built/bin/importing" >"$built/cut" && cat "$built/cut" >"$built/bin/importing"
expect "a program that this host cannot run" "Error: this host cannot run $built/bin/importing: REASON" "$(import | sed -nE 's/^(Error: this host cannot run [^ ]+: ).+/\1REASON/p')"
mv "$built/Importing.olean" "$built/lib/lean"
expect "the interpreter" "$(interpreted lean Interpreted.lean)" "$(interpreted wean Interpreted.lean)"
expect "a text, compiled" "nobody provides sameText, $OBJECTS" "$(compiled wean text)"
expect "a text, interpreted" "nobody provides sameText, $OBJECTS" "$(interpreted wean Text.lean)"
expect "nine numbers, compiled" "nobody provides nine, $MANY" "$(compiled wean nine)"
expect "nine numbers, interpreted" "nobody provides nine, $MANY" "$(interpreted wean Nine.lean)"
# Lean itself ends here with a segmentation fault
expect "a function that is nowhere" "Could not find native implementation of external declaration 'isNowhere'" "$(interpreted wean Nowhere.lean)"
# a package that Lean's lake has built, C and all, is taken over
prepare taken "$shipped"
expect "lake build after Lean's" "Build completed successfully" "$(cd "$made/taken" && PATH=$bin:$PATH lake build 2>&1 | grep -o '^Build completed successfully')"
expect "the program made after Lean's" "$(compiled lean)" "$(compiled taken)"
expect "made by wean, not by Lean" '#!/bin/sh' "$(head -c 9 "$made/taken/.lake/build/bin/run")"
finish
