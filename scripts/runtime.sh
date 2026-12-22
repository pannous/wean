#!/usr/bin/env bash
# scripts/runtime.sh: elaborates the runtime (wean/Runtime) into data/lean/runtime, where the backend finds it.
#   runtime.sh [<folder>]   into another folder, to check a change while programs are made with what is there
# Not by lake: that would emit C, which the runtime's WebAssembly instructions have none of.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$PWD/${1:-data/lean/runtime}
lean=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' wean/lean-toolchain)/bin/lean
export LEAN_PATH=$OUT
declare -A done=()
build() { # a module after those it imports, if it or one of them is newer than what was made of it
	local module=$1 file=wean/${1//.//}.lean made=$OUT/${1//.//}.olean needed newest=no
	[ -n "${done[$module]:-}" ] && return
	for needed in $(sed -nE 's/^import ((Runtime|Backend|Kernel)[A-Za-z.]*)$/\1/p' "$file"); do
		build "$needed"
		[ "$OUT/${needed//.//}.olean" -nt "$made" ] && newest=yes
	done
	if [ $newest = yes ] || [ "$file" -nt "$made" ]; then
		mkdir -p "$(dirname "$made")"
		"$lean" -R wean -o "$made" "$file"
	fi
	done[$module]=1
}
build Runtime
# what programs need that import Lean's terms, its environment, or its compiled code
build Runtime.Terms
build Runtime.Kernel
build Runtime.Interpreter
build Runtime.Shell
build Runtime.Library
# libuv's part of it
for part in Timer Tcp Udp Dns Interfaces Signal System; do build Runtime.Uv.$part; done
# the backend, to be a program that it makes itself
build Backend.Main
