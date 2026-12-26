#!/usr/bin/env bash
# test/backend/width.sh: programs whose addresses have 32 bits and 64 (scripts/wasm.sh make [--wide], notes/address-width.md); which of a wean has which says widths.sh.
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

made=data/lean/programs narrow=data/lean/narrow wide=data/lean
backend() { # <module> <option>…: a program of parts that do not fit it
	LEAN_SYSROOT=$lean LEAN_PATH=$narrow/modules:$made data/lean/seed/bin/backend "${@:2}" "$1" "$made/unfit.wasm" 2>&1
	[ ! -e "$made/unfit.wasm" ] || { rm "$made/unfit.wasm"; echo "it was made"; }
}
unfit="uncaught exception: the runtime was compiled for"
expect "a wide program on the narrow runtime" "$unfit narrow addresses, and the program is to have wide ones" "$(backend «program_numbers» --wide --runtime=$narrow/modules)"
expect "a narrow program on the wide runtime" "$unfit wide addresses, and the program is to have narrow ones" "$(backend «program_numbers» --runtime=$wide/modules)"
# the libraries are there once wean is made (scripts/wasm.sh wean [--narrow])
index=$narrow/wean/library.index
[ ! -f $index ] || expect "a wide program on the narrow library" "uncaught exception: the library has narrow addresses, and the program is to have wide ones" \
	"$(backend LakeMain --wide --runtime=$wide/modules --on=$index)"
index=$wide/wean/library.index
[ ! -f $index ] || expect "a narrow program on the wide library" "uncaught exception: the library has wide addresses, and the program is to have narrow ones" \
	"$(backend LakeMain --runtime=$narrow/modules --on=$index)"
[ $bad = 1 ] || echo "both widths are right"
exit $bad
