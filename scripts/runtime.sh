#!/usr/bin/env bash
# scripts/runtime.sh: elaborates the runtime, the backend, the kernel and the certificates (wean/) into data/lean/modules, where the backend finds it.
# All are below the name `wean`, so that they are no package's; only the certificates are a library of their own, which packages may build.
#   runtime.sh narrow|wide [<folder>]   for addresses of 32 or of 64 bits, where scripts/wasm.sh has them (notes/address-width.md); into
#                                       another folder, to check a change while programs are made with what is there
set -euo pipefail
cd "$(dirname "$0")/.."
WIDTH=${1:-}
case $WIDTH in
narrow) OUT=data/lean/narrow/modules ;;
wide) OUT=data/lean/modules ;;
*) sed -n '4,5p' "$0" >&2; exit 2 ;;
esac
OUT=$PWD/${2:-$OUT}
# wean's own, which scripts/wasm.sh puts there
lean=$PWD/data/lean/seed/bin/lean
export LEAN_PATH=$OUT
built=' ' # the modules that are done
# the one that says for which width the others are compiled (wean/Runtime/Width.lean), with the word for this one
WIDTH_MODULE=wean.Runtime.Width
widths=$OUT/widths
mkdir -p "$widths/wean/Runtime"
named=$widths/named.$$
sed "s/^\(@\[inline\] def width : Backend.Width := \.\)[a-z]*\$/\1$WIDTH/" "wean/Runtime/Width.lean" >"$named"
grep -q "Backend.Width := .$WIDTH\$" "$named" || { echo "runtime.sh: wean/Runtime/Width.lean names no width" >&2; exit 1; }
cmp -s "$named" "$widths/wean/Runtime/Width.lean" && rm "$named" || mv "$named" "$widths/wean/Runtime/Width.lean"
build() { # a module after those it imports, if it, a text it includes, one of them or lean is newer than what was made of it
	local module=$1 folder=wean file made=$OUT/${1//.//}.olean needed newest=no
	[[ $module != wean.* ]] || folder=.
	[ "$module" != $WIDTH_MODULE ] || folder=$widths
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
# what the command wean adds to Lean's elaborator, and what makes images of module files
build Certificates.Elaborate
build wean.ImageMaker
