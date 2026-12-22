#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh build                        the backend and the runtime, what changed of them
#   wasm.sh make <file.lean>             data/lean/programs/program_<name>, which runs its .cwasm, the host's translation of .wasm;
#                                        what nobody provides goes to its .missing
#   wasm.sh run <file.lean> [<argument>…]  build, make and run
#   wasm.sh wean                         the command wean (wean/Command.lean), in data/lean/wean with Lean's library
#   wasm.sh lean <argument>…             that command, called as lean is
set -euo pipefail
tree=$(cd "$(dirname "$0")/.." && pwd)
bin=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$tree/wean/lean-toolchain")/bin
made=$tree/data/lean/programs
host=$tree/data/host/host
export LEAN_PATH=$tree/data/lean/runtime:$made
# whatever other lean is in PATH
export LEAN_SYSROOT; LEAN_SYSROOT=$(dirname "$bin")

# the module and the files of a program: a name of its own, for a program named init would hide Lean's Init
nameOf() { echo "program_$(basename "$1" .lean)"; }

# wasmtime's C library: unpacked in data/host/wasmtime, else the first one that came with a command wasmtime of PATH
engineFolder() {
	local command folder
	for folder in "$tree/data/host/wasmtime" $(type -ap wasmtime | while read -r command; do dirname "$(dirname "$(readlink -f "$command")")"; done); do
		[ -f "$folder/include/wasmtime.h" ] && { echo "$folder"; return; }
	done
	echo "wasm.sh: no C library of wasmtime (notes/cloud/compare.md)" >&2
	return 1
}
makeHost() {
	local library
	[ "$tree/host/host.c" -nt "$host" ] || return 0
	mkdir -p "$(dirname "$host")"
	library=$(engineFolder) || exit 1
	cc -O2 -Wall -Wextra -Wno-sign-compare -Wno-cast-function-type -std=gnu23 -I"$library/include" "$tree/host/host.c" -L"$library/lib" -lwasmtime -Wl,-rpath,"$library/lib" -lm -lpthread -o "$host"
}
build() {
	mkdir -p "$made"
	makeHost
	"$bin/lake" --dir="$tree/wean" build backend >"$made/build.log" 2>&1 || { cat "$made/build.log" >&2; exit 1; }
	bash "$tree/scripts/runtime.sh"
}
# a program that can be called: the host with the program's code, and the program's own place as its name
launcher() { # <program.cwasm> <program>
	printf '#!/bin/sh\nexec %q run %q %q "$@"\n' "$host" "$1" "$2" >"$2"
	chmod +x "$2"
}
make() {
	local name; name=$(nameOf "$1")
	"$bin/lean" -R "$(dirname "$1")" -o "$made/$name.olean" -Dlinter.all=false "$1" >"$made/$name.messages" || { cat "$made/$name.messages" >&2; return 1; }
	"$tree/data/lean/bin/backend" "«$name»" "$made/$name.wasm" 2>"$made/$name.missing" || { cat "$made/$name.missing" >&2; return 1; }
	"$host" compile "$made/$name.wasm" "$made/$name.cwasm"
	launcher "$made/$name.cwasm" "$made/$name"
}
start() { # <file.lean> <argument>…
	local name; name=$(nameOf "$1"); shift
	unset LEAN_PATH LEAN_SYSROOT
	exec "$made/$name" "$@"
}
# a folder as Lean's own, where the command finds the library from its own place
home=$tree/data/lean/wean
wean() {
	make "$tree/wean/Command.lean"
	mkdir -p "$home/bin"
	ln -sfn "$(dirname "$bin")/lib" "$home/lib"
	mv "$made/program_Command.cwasm" "$home/bin/wean.cwasm"
	launcher "$home/bin/wean.cwasm" "$home/bin/wean"
	ln -sf wean "$home/bin/lean"
	# the solver that Lean brings: its answers are proofs that wean checks
	ln -sf "$bin/cadical" "$home/bin/cadical"
}
command=$1; shift
case $command in
build) build ;;
make) make "$1" ;;
start) start "$@" ;;
wean) build; wean ;;
lean) unset LEAN_PATH LEAN_SYSROOT; exec "$home/bin/wean" "$@" ;;
run) build; make "$1"; start "$@" ;;
*) sed -n '2,8p' "$0" >&2; exit 2 ;;
esac
