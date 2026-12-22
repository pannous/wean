#!/bin/bash
# scripts/library-page.sh [--help] [--lib <folder>] [--page <file>]: writes the generated part of wiki/standard-library.md
# from the header comments of lib/*.wap: a heading per module, its name, and its header text, in file name order.
# The page above the marker is kept unchanged; without a marker the whole page is the intro and the marker is added.
set -euo pipefail

MARKER='<!-- generated below by scripts/library-page.sh -->'
HEADING='## Module headers'
LIBRARY_FOLDER="$(cd "$(dirname "$0")/.." && pwd)/lib"
PAGE="$(cd "$(dirname "$0")/.." && pwd)/wiki/standard-library.md"

usage() {
	sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'
	printf 'options:\n  --lib <folder>   the folder of the modules (default: lib/ of this tree)\n  --page <file>    the page to write (default: wiki/standard-library.md of this tree)\n  --help           this text\n'
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit 0 ;;
		--lib) LIBRARY_FOLDER="${2:?--lib needs a folder}"; shift 2 ;;
		--page) PAGE="${2:?--page needs a file}"; shift 2 ;;
		*) echo "library-page: unknown option $1 (see --help)" >&2; exit 2 ;;
	esac
done
[ -d "$LIBRARY_FOLDER" ] || { echo "library-page: no folder $LIBRARY_FOLDER" >&2; exit 1; }
[ -f "$PAGE" ] || { echo "library-page: no page $PAGE" >&2; exit 1; }

# the module's header: its leading comment lines (after a shebang), the comment mark and one space dropped
header_of() {
	awk 'NR == 1 && /^#!/ { next } /^#/ { sub(/^# ?/, ""); if ($0 !~ /^TODO/) print; next } { exit }' "$1"
}

intro="$(awk -v marker="$MARKER" '$0 == marker { exit } { print }' "$PAGE")"
{
	printf '%s\n' "$intro"
	printf '\n%s\n\n%s\n' "$MARKER" "$HEADING"
	for module in "$LIBRARY_FOLDER"/*.wap; do
		printf '\n### %s\n\n' "$(basename "$module" .wap)"
		header_of "$module"
	done
} > "$PAGE.tmp"
mv "$PAGE.tmp" "$PAGE"
