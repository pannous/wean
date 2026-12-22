#!/bin/bash
# test/kernel/oracle.sh: what the pinned Lean says, for wean's kernel to be compared with (tests only, never wean itself).
#   oracle.sh export <Module>… [-- <constant>…]   the modules' declarations in lean4export's format
#   oracle.sh judge <file.ndjson>…                the verdict of Lean's kernel on each declaration (Oracle.lean)
# Both programs are built once into data/oracle; the exporter's source is fetched into data/lean4export.
set -euo pipefail
EXPORTER_URL=https://github.com/leanprover/lean4export
EXPORTER_COMMIT=076e8e57707e813375e8f9da8bf989799ace9680  # tag v4.34.0, export format 3.1.0
LEAN_VERSION=v4.34.1

here=$(cd -P "$(dirname "$0")" && pwd -P); tree=$(cd "$here/../.." && pwd -P)
lean_home=$HOME/.elan/toolchains/leanprover--lean4---$LEAN_VERSION
exporter=$tree/data/lean4export; built=$tree/data/oracle
usage() { sed -n '2,4p' "$0" | cut -c3-; exit "$1"; }
[[ -x $lean_home/bin/lean ]] || { echo "oracle: no Lean $LEAN_VERSION at $lean_home" >&2; exit 2; }

[[ -d $exporter ]] || git clone -q "$EXPORTER_URL" "$exporter"
[[ $(git -C "$exporter" rev-parse HEAD) == "$EXPORTER_COMMIT" ]] || git -C "$exporter" checkout -q "$EXPORTER_COMMIT"
# program <name> <module>…: the modules compiled in order and linked to $built/<name>
program() {
	local name=$1; shift
	local objects=() module root
	mkdir -p "$built/Export"
	for module in "$@"; do
		root=$exporter; [[ -f $here/$module.lean ]] && root=$here
		(cd "$root" && LEAN_PATH=$built "$lean_home/bin/lean" -o "$built/$module.olean" -c "$built/$module.c" "$module.lean")
		"$lean_home/bin/leanc" -c -O2 -o "$built/$module.o" "$built/$module.c"
		objects+=("$built/$module.o")
	done
	"$lean_home/bin/leanc" -rdynamic -o "$built/$name" "${objects[@]}"
}
newer() { [[ ! -x $1 || $2 -nt $1 ]]; }

case ${1-} in
	export) shift; ! newer "$built/exporter" "$exporter/Main.lean" || program exporter Export Main
		PATH=$lean_home/bin:$PATH exec "$built/exporter" "$@" ;;
	judge) shift; ! newer "$built/judge" "$here/Oracle.lean" || program judge Export/Parse Oracle
		exec "$built/judge" "$@" ;;
	-h | --help) usage 0 ;;
	*) usage 2 >&2 ;;
esac
