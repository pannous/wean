#!/usr/bin/env bash
# A wap program built to a native executable: compiled by wap to a module, which wasm2c writes as C, which cc
# builds with wasm2c's runtime, lib/native/wasi.c and the C glue of its imports (main.c, glue.awk beside this
# script). wasm2c takes no GC type, so its texts, lists, enums and class instances are in the module's memory
# (memory.wap beside this script), as the compiler writes them for `native`, which reads types/memory_texts.wap and
# types/memory_lists.wap in the place of types/text_bytes.wap and types/list_items.wap; an uncaught raise is written to
# stderr. Maps and catches of a text are in its memory too; `any`, `number` and the enum cases holding them stay GC
# values it cannot use.
#   wap/extensions/native/build.sh [--standalone] [--fast] [--wap <executable>] <compiler.wasm> <program.wap> <executable> [<C compiler arguments>…]
# --standalone: the parts of the compiler's seed folder (scripts/lib/wap-beside.sh WAP_PARTS) built into the executable,
# which the native wap unpacks once into its cache folder (main.c wap_seed, linking.wap seed_folder_found) in place of
# a wap-seed/ folder beside it; and each library -l<name> whose static library lib<name>.a is in a -L folder linked
# whole into it (its functions are found by name, so no reference pulls them in): one file, needing only the system's
# --fast: the program's ints are machine words (wiki/fast.md), as the native wap's own are: it carries C's 64 bits as they
# are, a double's among them
# the arguments after the executable are the C compiler's, the libraries the program's C functions are in:
# scripts/lib/wap-beside.sh wap_linked's for the native wap (driver.wap)
# The compiler runs on the native wap given by --wap (`wap build` passes itself, so it works from any folder, from
# the seed folder beside an installed wap), else on the native wap on PATH, else on wasmtime (scripts/lib/wap-host.sh).
# The C headers are lib/ beside this script (the seed folder's or the tree's). The build's files go in
# <executable>.build/
set -euo pipefail
C_COMPILER=cc
# -std=gnu23: wasm2c writes C23 (static asserts without a message), and glibc shows POSIX (sigaction, sigaltstack) only
# to a GNU dialect
C_FLAGS="-O2 -std=gnu23"
MODULE_NAME=program
WASM2C_RUNTIME=share/wabt/wasm2c
WABT_HEADERS=include
STANDALONE_OPTION=--standalone
# spelled the same in extensions/options.wap CommandOption.Fast, which the compiler reads
FAST_OPTION=--fast
# the seed's name: the first digits of its parts' contents hashed, so a seed built again unchanged finds its unpacked folder
SEED_NAME_DIGITS=12
# the main thread's stack, 256 MB (lib/native/wasi.c PROGRAM_STACK_BYTES, the thread it gives elsewhere)
MAIN_STACK_BYTES=0x10000000

# spelled the same in wap/extensions/native/driver.wap WAP_OPTION, which passes it
WAP_OPTION=--wap
standalone="" wap_executable="" fast=()
while true; do
	case ${1-} in
		"$STANDALONE_OPTION") standalone=1; shift ;;
		"$FAST_OPTION") fast=("$FAST_OPTION"); shift ;;
		"$WAP_OPTION") wap_executable=${2-}; shift $(($# > 1 ? 2 : 1)) ;;
		*) break ;;
	esac
done
[ $# -ge 3 ] || { echo "usage: $0 [$STANDALONE_OPTION] [$FAST_OPTION] [$WAP_OPTION <executable>] <compiler.wasm> <program.wap> <executable> [<C compiler arguments>…]" >&2; exit 2; }
compiler=$1 program=$2 executable=$3
shift 3
# whole_archive <static library>: the linker's arguments that link all of it
whole_archive() {
	case $(uname -s) in
		Darwin) echo "-Wl,-force_load,$1" ;;
		*) echo "-Wl,--whole-archive,$1,--no-whole-archive" ;;
	esac
}
# the linker's arguments each system spells its own way: the executable's own C functions (main.c native_call,
# wap_host_callback) exported, found by name as libc's are; on Windows its threads (winpthreads, linked in, so no
# DLL of the compiler's goes with it) and a main thread's stack as deep as the others give it (Windows gives 1 MB,
# macOS 8 MB; lib/native/wasi.c runs the program on macOS's main thread): deeper than the wasm stack a run may take
# (run.wap WASM_STACK_BYTES), so a recursion too deep traps in wasm, never overflows the host
system_linked() {
	case $(uname -s) in
		MINGW* | MSYS*) echo "-Wl,--export-all-symbols -Wl,-Bstatic -lpthread -Wl,-Bdynamic -Wl,--stack,$MAIN_STACK_BYTES" ;;
		Darwin) echo "-rdynamic -Wl,-stack_size,$MAIN_STACK_BYTES" ;;
		*) echo "-rdynamic" ;;
	esac
}
# the C compiler's arguments of a standalone build: each -l<name> with a lib<name>.a in a -L folder replaced by it whole
statically_linked() {
	local argument folder folders=() static
	for argument in "$@"; do case $argument in -L*) folders+=("${argument#-L}") ;; esac; done
	for argument in "$@"; do
		static=""
		case $argument in -l*) for folder in ${folders[@]+"${folders[@]}"}; do [ -f "$folder/lib${argument#-l}.a" ] && static=$folder/lib${argument#-l}.a && break; done ;; esac
		if [ -n "$static" ]; then whole_archive "$static"; else echo "$argument"; fi
	done
}
if [ -n "$standalone" ] && [ $# -gt 0 ]; then
	linked=()
	while IFS= read -r argument; do linked+=("$argument"); done < <(statically_linked "$@")
	set -- "${linked[@]}"
fi
here="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# the C headers travel with this script, never with the compiler: the seed folder's lib/ (two folders up) or the tree's (three)
library=$(for up in ../.. ../../..; do [ -d "$here/$up/lib/native" ] && { cd -P "$here/$up/lib" && pwd -P; break; }; done)
[ -n "$library" ] || { echo "build.sh: no lib/native beside this script ($here)" >&2; exit 1; }
# wap_compiled <arguments>: the compiler run by the wap given, else by the host
if [ -n "$wap_executable" ]; then wap_compiled() { "$wap_executable" "$@"; }
else source "$here/../../../scripts/lib/wap-host.sh"; wap_compiled() { wap_ran "$@"; }; fi
# a call in last place is wasm's return_call, which wasm2c writes correctly only after 1.0.42: the Homebrew keg
# wabt-head (a local tap) stands in for wabt until then
# TODO (card tail-call-slowdown) at wabt 1.0.43: brew unpin wabt-head && brew uninstall wabt-head && brew upgrade wabt && brew link wabt
wasm2c=$(command -v wasm2c) || { echo "no wasm2c on the PATH (brew install wabt)" >&2; exit 1; }
wabt="$(cd -P "$(dirname "$(readlink -f "$wasm2c")")/.." && pwd -P)"
building="$executable.build"
mkdir -p "$building" && building="$(cd -P "$building" && pwd -P)"
[ -z "$standalone" ] || source "$here/../../../scripts/lib/wap-beside.sh" || { echo "--standalone needs wap's tree" >&2; exit 1; }
# (the library the compiler compiled once, types.wasm, is the GC one: a native build compiles the types module's files
# anew, from their code in the warm state, its own files for texts and lists among them)
wap_compiled "$compiler" ${fast[@]+"${fast[@]}"} native "$program" "$building/$MODULE_NAME.wasm"
"$wasm2c" "$building/$MODULE_NAME.wasm" -n "$MODULE_NAME" -o "$building/$MODULE_NAME.c"
seed=()
if [ -n "$standalone" ]; then
	seeded="$(dirname "$compiler")"
	parts=("${WAP_PARTS[@]}" $(cd "$seeded" && echo $WAP_LIBRARY_LINKED))
	(cd "$seeded" && COPYFILE_DISABLE=1 tar -cf "$building/seed.tar" "${parts[@]}")
	seed_name=seed-$(cd "$seeded" && find "${parts[@]}" -type f | sort | xargs shasum | shasum | cut -c1-$SEED_NAME_DIGITS)
	seed=(-DWAP_SEED="\"$building/seed.tar\"" -DWAP_SEED_NAME="\"$seed_name\"")
fi
awk -f "$here/glue.awk" "$building/$MODULE_NAME.h" >"$building/glue.c"
"$C_COMPILER" $C_FLAGS $(system_linked) ${seed[@]+"${seed[@]}"} -I"$building" -I"$wabt/$WASM2C_RUNTIME" -I"$wabt/$WABT_HEADERS" -I"$library" -o "$executable" \
	"$building/$MODULE_NAME.c" "$here/main.c" "$wabt/$WASM2C_RUNTIME/wasm-rt-impl.c" "$wabt/$WASM2C_RUNTIME/wasm-rt-mem-impl.c" "$wabt/$WASM2C_RUNTIME/wasm-rt-exceptions-impl.c" -lm "$@"
rm -rf "$building"
