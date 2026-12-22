#!/usr/bin/env bash
# test/kernel/alone.sh: each module of Lean as a file of its own for compare.sh: its declarations with what they need, the
# theorems of other modules as axioms (Alone.lean). All of them together are all of Lean, a module costs seconds.
#   alone.sh modules <Init|Std|Lean>…       the names of the modules there
#   alone.sh export <folder> <Module>…      <folder>/<Module>.ndjson of each, RUNNERS (3) at once
set -euo pipefail
LEAN_VERSION=v4.34.1
RUNNERS=${RUNNERS:-3}

here=$(cd -P "$(dirname "$0")" && pwd -P); tree=$(cd "$here/../.." && pwd -P)
lean_home=$HOME/.elan/toolchains/leanprover--lean4---$LEAN_VERSION
built=$tree/data/oracle; program=$built/alone
usage() { sed -n '4,5p' "$0" | cut -c3- >&2; exit 2; }
# the exporter's own module is compiled by oracle.sh
program_built() {
	[ ! -x "$program" ] || [ "$here/Alone.lean" -nt "$program" ] || return 0
	[ -f "$built/Export.o" ] || bash "$here/oracle.sh" export Init.Prelude >/dev/null
	(cd "$here" && LEAN_PATH=$built "$lean_home/bin/lean" -o "$built/Alone.olean" -c "$built/Alone.c" Alone.lean)
	"$lean_home/bin/leanc" -c -O2 -o "$built/Alone.o" "$built/Alone.c"
	"$lean_home/bin/leanc" -rdynamic -o "$program.part" "$built/Export.o" "$built/Alone.o"
	mv "$program.part" "$program"
}
case ${1-} in
	modules) shift; [ $# -gt 0 ] || usage
		cd "$lean_home/lib/lean"
		for area in "$@"; do find "$area.olean" "$area" -name '*.olean'; done | sed 's/\.olean$//; s|/|.|g' | LC_ALL=C sort ;;
	export) shift; [ $# -gt 1 ] || usage
		folder=$1; shift
		mkdir -p "$folder"; program_built
		# the exporter is the installed Lean's program and finds its library through it
		export PATH=$lean_home/bin:$PATH
		printf '%s\0' "$@" | xargs -0 -P "$RUNNERS" -I {} nice -n 19 "$program" {} "$folder/{}.ndjson" ;;
	*) usage ;;
esac
