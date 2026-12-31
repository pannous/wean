#!/usr/bin/env bash
# counted.sh [<host>]: limits that are the same on every machine (host/host.c --steps, --pages), by what a small program with two stacks
# does within them. A line for each check; exit 0 if all hold.
set -uo pipefail
tree=$(cd "$(dirname "$0")/../.." && pwd)
host=${1:-$tree/data/host/host}
work=$tree/data/counted
# what the program takes, on each machine
STEPS=100288
AT_LIMIT=124 NO_MEMORY=7 NOT_FOR_THIS_HOST=134 WRONG_USE=2
ENOUGH=1000000
failed=0
mkdir -p "$work"
wat2wasm --enable-threads "$tree/test/backend/counted/two_stacks.wat" -o "$work/two.wasm" && "$host" compile "$work/two.wasm" "$work/plain.cwasm" &&
	"$host" compile --counted "$work/two.wasm" "$work/counted.cwasm" || { echo "✗ the program is not made"; exit 1; }
check() { # <what> <status> <text> <option of run>… <program>
	local said status
	said=$("$host" run "${@:4}" two 2>&1); status=$?
	if [ $status = "$2" ] && [[ $said == *"$3"* ]]; then echo "✓ $1"; else echo "✗ $1: status $status, $said"; failed=1; fi
}
check "both stacks take from one number" 0 "$STEPS steps" --steps $ENOUGH "$work/counted.cwasm"
check "one more is enough" 0 "$STEPS steps" --steps $((STEPS + 1)) "$work/counted.cwasm"
check "so many are not" $AT_LIMIT "stopped after $STEPS steps" --steps $STEPS "$work/counted.cwasm"
check "101 pages are enough" 0 "" --steps $ENOUGH --pages 101 "$work/counted.cwasm"
check "100 are not" $NO_MEMORY "" --steps $ENOUGH --pages 100 "$work/counted.cwasm"
check "a program that does not count is refused, not run without a limit" $NOT_FOR_THIS_HOST "without fuel" --steps $ENOUGH "$work/plain.cwasm"
check "a limit that is no number too" $WRONG_USE "usage" --steps many "$work/counted.cwasm"
check "without a limit nothing is said" 0 "" "$work/plain.cwasm"
exit $failed
