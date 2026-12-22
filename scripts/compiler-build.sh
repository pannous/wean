#!/usr/bin/env bash
# scripts/compiler-build.sh: a tree's built compiler carried from one machine to another, so a run there for the same
# tree builds only what is its own system's (the native wap, the machine code *.cwasm): the cloud's landing run packs
# it, the Mac's landing places it before its smoke test
#   scripts/compiler-build.sh pack <tree> <archive>    the portable files of the tree's built compiler folder
#                                                      (test/wap/compile.sh), and its key, in one xz archive
#   scripts/compiler-build.sh place <tree> <archive>   the archive's files put whole into the folder the tree's tests
#                                                      find (wap1-<key> in the store), when its key is the tree's
set -uo pipefail
# the file in the archive naming the inputs it was built from (wap_compiler_key)
KEY_FILE=compiler.key
# the compiler steps a build makes: wap0 by the seed, wap1 by wap0 (test/wap/compile.sh)
BUILT_STEPS=1
MACHINE_CODE='*.cwasm'
USAGE_STATUS=2

usage() { sed -n '2,8s/^# \{0,1\}//p' "$0"; }
fail() { echo "compiler-build: $*" >&2; exit 1; }
[ $# -eq 3 ] && [[ $1 == pack || $1 == place ]] || { usage >&2; exit $USAGE_STATUS; }
action=$1 archive=$3
tree=$(cd "$2" 2>/dev/null && pwd -P) || { echo "compiler-build: no tree at $2" >&2; exit $USAGE_STATUS; }
source "$tree/scripts/lib/wap-beside.sh" && source "$tree/scripts/lib/platform.sh" || fail "$tree is no wap tree"
command -v wap >/dev/null || fail "no native wap on PATH: its seed names the compiler (scripts/refresh-seed.sh)"
key=$(wap_compiler_key "$tree" "$(wap_seed_found)") || fail "the key of $tree was not computed"
folder="$(wap_builds_found "$tree")/wap1-$key"
# the folder's portable parts: each compiler step, its library and warm state, the library modules the steps wrote,
# what a compiler reads beside itself and its seed folder, the tools built; not the source a build copied in
parts=("${WAP_LIBRARY_MODULE##*/}" "${WAP_WARM##*/}" "${WAP_BESIDE[@]}" "${WAP_SOURCES[@]}" wap-seed)
for ((step = 0; step <= BUILT_STEPS; step++)); do parts+=("wap$step.wasm"); done
# (macOS's tar writes no extended attributes or ._ files, which GNU tar names and skips)
packed() { COPYFILE_DISABLE=1 tar --no-xattrs --exclude "$MACHINE_CODE" -cJf "$@"; }

if [ "$action" = pack ]; then
	build_output_ready "$folder/wap$BUILT_STEPS.wasm" && build_output_ready "$folder/wap-seed/wap.wasm" || fail "$folder holds no built compiler and seed folder: run test/wap/test_hello.sh in $tree first"
	scratch=$(mktemp -d "$(wap_tree_data "$tree")/pack.XXXXXX") || exit 1
	trap 'rm -rf "$scratch"' EXIT
	echo "$key" >"$scratch/$KEY_FILE"
	parts+=($(cd "$folder" && echo $WAP_LIBRARY_LINKED))
	packed "$archive" -C "$scratch" "$KEY_FILE" -C "$folder" "${parts[@]}" || fail "$archive was not written"
	echo "compiler-build: packed wap1-$key into $archive ($(du -h "$archive" | cut -f1))"
	exit 0
fi

[ -f "$archive" ] || fail "no archive at $archive"
packed_key=$(tar -xJOf "$archive" "$KEY_FILE" 2>/dev/null)
[ "$packed_key" = "$key" ] || fail "$archive holds the compiler of key '$packed_key', not $tree's $key: its tree, its seed or the build's steps differ; nothing placed"
if build_output_ready "$folder/wap$BUILT_STEPS.wasm"; then echo "compiler-build: $folder is there already: nothing placed"; exit 0; fi
building=$folder.$$
mkdir -p "$building" && tar -xJf "$archive" -C "$building" --exclude "$KEY_FILE" || { rm -rf "$building"; fail "$archive did not unpack"; }
placed "$building" "$folder" "wap$BUILT_STEPS.wasm" || fail "the compiler was not placed"
echo "compiler-build: placed $archive into $folder"
