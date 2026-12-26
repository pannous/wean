#!/usr/bin/env bash
# test/backend/width.sh: programs whose addresses have 32 bits and 64 (scripts/wasm.sh make [--wide], notes/address-width.md).
# Both answer as Lean does (test/backend/width/*.lean), a wide one has more than 4 GB, and what is of one width is refused for the other.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
cd "$(dirname "$0")/../.."
lean=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' wean/lean-toolchain)
files=test/backend/width
NO_MEMORY='INTERNAL PANIC: out of memory'
bad=0
expect() { # <what> <wanted> <answer>
	[ "$2" = "$3" ] || { bad=1; printf '%s:\n  wanted %s\n  got    %s\n' "$1" "$2" "$3"; }
}
answer() { # <file> [--wide]
	bash scripts/wasm.sh make "${@:2}" "$files/$1.lean" >/dev/null && bash scripts/wasm.sh start "${@:2}" "$files/$1.lean" 2>&1
}
bash scripts/wasm.sh build --wide || exit 1
wanted=$("$lean/bin/lean" --run $files/numbers.lean)
expect "numbers, narrow" "$wanted" "$(answer numbers)"
expect "numbers, wide" "$wanted" "$(answer numbers --wide)"
expect "6 GB, narrow" "$NO_MEMORY" "$(answer large)"
expect "6 GB, wide" "$("$lean/bin/lean" --run $files/large.lean)" "$(answer large --wide)"

made=data/lean/programs
backend() { # <option>…: the program of the numbers with parts that do not fit it
	LEAN_SYSROOT=$lean LEAN_PATH=data/lean/modules:$made data/lean/seed/bin/backend "$@" «program_numbers» "$made/unfit.wasm" 2>&1
	[ ! -e "$made/unfit.wasm" ] || { rm "$made/unfit.wasm"; echo "it was made"; }
}
unfit="uncaught exception: the runtime was compiled for"
expect "a wide program on the narrow runtime" "$unfit narrow addresses, and the program is to have wide ones" "$(backend --wide --runtime=data/lean/modules)"
expect "a narrow program on the wide runtime" "$unfit wide addresses, and the program is to have narrow ones" "$(backend --runtime=data/lean/wide/modules)"
[ $bad = 1 ] || echo "both widths are right"
exit $bad
