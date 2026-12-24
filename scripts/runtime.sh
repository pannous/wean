#!/usr/bin/env bash
# scripts/runtime.sh: elaborates the runtime, the backend, the kernel and the certificates (wean/) into data/lean/modules, where the backend finds it.
# All are below the name `wean`, so that they are no package's; only the certificates are a library of their own, which packages may build.
#   runtime.sh [<folder>]   into another folder, to check a change while programs are made with what is there
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$PWD/${1:-data/lean/modules}
# wean's own, which scripts/wasm.sh puts there
lean=$PWD/data/lean/seed/bin/lean
export LEAN_PATH=$OUT
built=' ' # the modules that are done
build() { # a module after those it imports, if it, a text it includes, one of them or lean is newer than what was made of it
	local module=$1 folder=wean file made=$OUT/${1//.//}.olean needed newest=no
	[[ $module != wean.* ]] || folder=.
	file=$folder/${module//.//}.lean
	[[ $built == *" $module "* ]] && return
	[ "$lean.cwasm" -nt "$made" ] && newest=yes
	for needed in $(sed -nE 's/^import ((wean|Certificates)\.[A-Za-z0-9.]*)$/\1/p' "$file"); do
		build "$needed"
		[ "$OUT/${needed//.//}.olean" -nt "$made" ] && newest=yes
	done
	for needed in $(sed -nE 's/.*include_str "([^"]*)".*/\1/p' "$file"); do
		[ "$(dirname "$file")/$needed" -nt "$made" ] && newest=yes
	done
	if [ $newest = yes ] || [ "$file" -nt "$made" ]; then
		mkdir -p "$(dirname "$made")"
		"$lean" -R "$folder" -o "$made" "$file"
	fi
	built+="$module "
}
build wean.Runtime
# what programs need that import Lean's terms, its environment, or its compiled code
build wean.Runtime.Terms
build wean.Runtime.Kernel
build wean.Runtime.Profile
build wean.Runtime.Interpreter
build wean.Runtime.Shell
build wean.Runtime.Library
# libuv's part of it
for part in Timer Tcp Udp Dns Interfaces Signal System; do build wean.Runtime.Uv.$part; done
# wean's own programs
build wean.Backend.Main
build wean.Kernel.Main
# what the command wean adds to Lean's elaborator
build Certificates.Elaborate
