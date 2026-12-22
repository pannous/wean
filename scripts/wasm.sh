#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh build                        the backend and the runtime, what changed of them
#   wasm.sh make <file.lean>             data/lean/programs/program_<name>.wasm, and .cwasm, the host's translation of it;
#                                        what nobody provides goes to its .missing
#   wasm.sh run <file.lean> [<argument>…]  build, make and run
set -euo pipefail
STACK_BYTES=$((64 << 20))
# without unwind information, which the host takes half a minute to clear away for a program of 100000 functions
FEATURES=(-W tail-call=y -C native-unwind-info=n)
tree=$(cd "$(dirname "$0")/.." && pwd)
bin=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$tree/wean/lean-toolchain")/bin
made=$tree/data/lean/programs
export LEAN_PATH=$tree/data/lean/runtime:$made

# the module and the files of a program: a name of its own, for a program named init would hide Lean's Init
nameOf() { echo "program_$(basename "$1" .lean)"; }

build() {
	mkdir -p "$made"
	"$bin/lake" --dir="$tree/wean" build backend >"$made/build.log" 2>&1 || { cat "$made/build.log" >&2; exit 1; }
	bash "$tree/scripts/runtime.sh"
}
make() {
	local name; name=$(nameOf "$1")
	"$bin/lean" -R "$(dirname "$1")" -o "$made/$name.olean" -Dlinter.all=false "$1" >"$made/$name.messages" || { cat "$made/$name.messages" >&2; return 1; }
	"$tree/data/lean/bin/backend" "«$name»" "$made/$name.wasm" 2>"$made/$name.missing" || { cat "$made/$name.missing" >&2; return 1; }
	wasmtime compile "${FEATURES[@]}" -o "$made/$name.cwasm" "$made/$name.wasm"
}
start() { # <file.lean> <argument>…
	local name; name=$(nameOf "$1"); shift
	exec wasmtime run --allow-precompiled -W max-wasm-stack=$STACK_BYTES "${FEATURES[@]}" --dir=. --dir=/ --env PWD="$PWD" --env TMPDIR="${TMPDIR:-/tmp}" "$made/$name.cwasm" "$@"
}
command=$1; shift
case $command in
build) build ;;
make) make "$1" ;;
start) start "$@" ;;
run) build; make "$1"; start "$@" ;;
*) sed -n '2,6p' "$0" >&2; exit 2 ;;
esac
