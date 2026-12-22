#!/usr/bin/env bash
# test/parser/oracle.sh: what the pinned Lean's parser reads, for wean's to be compared with (tests only, never wean itself).
#   oracle.sh build               the program (Syntax.lean), built once into data/parser
#   oracle.sh syntax <file.lean>  the file's syntax in the form of notes/parser.md
# The file's own commands run while it is read, so its working folder is a scratch one, and it gets no input.
set -euo pipefail
LEAN_VERSION=v4.34.1

here=$(cd -P "$(dirname "$0")" && pwd -P); tree=$(cd "$here/../.." && pwd -P)
lean_home=$HOME/.elan/toolchains/leanprover--lean4---$LEAN_VERSION
built=$tree/data/parser; program=$built/syntax
[[ -x $lean_home/bin/lean ]] || { echo "oracle: no Lean $LEAN_VERSION at $lean_home" >&2; exit 2; }
export PATH=$lean_home/bin:$PATH

case ${1-} in
	build)
		[[ ! -x $program || $here/Syntax.lean -nt $program ]] || exit 0
		mkdir -p "$built"
		(cd "$here" && lean -o "$built/Syntax.olean" -c "$built/Syntax.c" Syntax.lean)
		leanc -c -O2 -o "$built/Syntax.o" "$built/Syntax.c"
		leanc -rdynamic -o "$program.part" "$built/Syntax.o"
		mv "$program.part" "$program" ;;
	syntax)
		file=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
		scratch=$(mktemp -d "$built/run.XXXXXX")
		trap 'rm -rf "$scratch"' EXIT
		(cd "$scratch" && "$program" "$file" "$scratch/answer" </dev/null >/dev/null)
		cat "$scratch/answer" ;;
	*) sed -n '2,4p' "$0" | cut -c3-; exit 2 ;;
esac
