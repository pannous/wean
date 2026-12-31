#!/usr/bin/env bash
# deep.sh [--wide]: how deep the calls of a program made with --counted go, by test/backend/counted/Deep.lean: always the same, and never so deep
# that the real stack is full (that would be status 134). A line for each check, with the steps it took; exit 0 if all hold.
set -uo pipefail
tree=$(cd "$(dirname "$0")/../.." && pwd)
program=$tree/data/lean/programs/program_Deep
AT_LIMIT=124
STEPS=100000000000 PAGES=32768
TOO_DEEP="calls go too deep"
failed=0
"$tree/scripts/wasm.sh" make --counted "$@" "$tree/test/backend/counted/Deep.lean" || { echo "✗ the program is not made"; exit 1; }
check() { # <what> <status> <text> <way> <count>: twice, and all of it the same
	local said again status
	said=$("$program" $STEPS $PAGES "$4" "$5" 2>&1); status=$?
	again=$("$program" $STEPS $PAGES "$4" "$5" 2>&1)
	if [ $status = "$2" ] && [[ $said == *"$3"* ]] && [ "$said" = "$again" ]; then echo "✓ $1: ${said//$'\n'/, }"
	else echo "✗ $1: status $status, $said; then $again"; failed=1; fi
}
check "calls within the limit" 0 10000 calls 10000
check "what is given back is there anew" 0 1000000 often 10000
check "a loop takes no depth" 0 10000000 turns 10000000
check "nor do two that end by calling each other" 0 "0 left" passes 10000000
check "calls beyond the limit" $AT_LIMIT "$TOO_DEEP" calls 10000000
exit $failed
