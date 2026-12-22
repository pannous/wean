# scripts/lib/wap-host.sh: what runs wap's modules (sourced by scripts/refresh-seed.sh and wap/extensions/native/build.sh):
# the native wap on PATH, else (the first build on a new machine) wasmtime's own command with the proposals wap's
# modules use, calling their main with the module's path as its program's
WASMTIME_PROPOSALS=gc=y,function-references=y,exceptions=y
# the native wap's wasm stack (wap/extensions/native/run.wap WASM_STACK_BYTES), which a compile of wap's compiler needs,
# inside a process stack let grow as far as the system allows
WASMTIME_STACK=max-wasm-stack=251658240
# every compile on the native wap takes one of the machine's job slots, in place inside a run that holds one: a compile
# of wap's compiler peaks over 3 GB, and the builds of six trees at once outside the slots swapped the machine
JOB_SLOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)/job-slot.sh"
# wap_ran <module.wasm> [<arguments>…]: the module run with the arguments, its status the run's
wap_ran() { if command -v wap >/dev/null; then "$JOB_SLOT" wap "$@"; else wasmtime_ran "$@"; fi; }
# wasmtime_ran <module.wasm> [<arguments>…]: the module run on wasmtime's own command, as the native wap runs it; a
# machine with no native wap yet takes a `wap` command that does only this (.github/workflows/windows.yml); the native
# wap's caps before the module, each with its value (`--heap-mb 4096`), are its own, which wasmtime's command takes none of
wasmtime_ran() (
	while [[ $1 == --heap-mb || $1 == --seconds || $1 == --memory-gb ]]; do shift 2; done
	read=()
	for argument in "$@"; do read+=("$(module_path "$argument")"); done
	ulimit -s unlimited 2>/dev/null || ulimit -s "$(ulimit -H -s)" 2>/dev/null
	MSYS_NO_PATHCONV=1 wasmtime run -W "$WASMTIME_PROPOSALS,$WASMTIME_STACK" --dir . --dir "$(root_folder)" $(modules_preloaded "$1") --invoke main --argv0 "${read[0]}" "$(host_path "$1")" "${read[@]:1}"
)
# the modules a module imports, which the native wap links (wap/extensions/native/linking.wap module_path): its types
# module by its absolute path, the library by its hash's name (extensions/wasm/library.wap), each preloaded under that
# name, found by it in the module's bytes; an empty one is none yet (a build step's types module before the compiler
# writes it, scripts/lib/wap-beside.sh wap_stage_prepared)
modules_preloaded() {
	local name file
	for name in $(grep -aoE '/[A-Za-z0-9_./-]+\.wasm|types-[0-9]+\.wasm' "$1" | sort -u); do
		file=$(import_found "$name" "$1")
		[ -s "$file" ] && echo "--preload $name=$(host_path "$file")"
	done
}
# the file a module's import names: an absolute path as it stands, else the first there of the name beside the module,
# in the library folder the module records, in the seed folder beside the wap on PATH
import_found() {
	local folder
	case $1 in /*) guest_file "$1"; return ;; esac
	for folder in "$(dirname "$2")" "$(recorded_folder "$2")" "$(dirname "$(readlink -f "$(command -v wap)")")/wap-seed"; do
		[ -f "$folder/$1" ] && { echo "$folder/$1"; return; }
	done
}
# the folder of the library a compiled module records in its custom section (extensions/wasm/modules.wap): the path
# right after the section's name
recorded_folder() {
	local at
	at=$(grep -aob 'wap\.library/' "$1" | tail -1 | cut -d: -f1)
	[ -n "$at" ] && tail -c +$((at + 12)) "$1" | grep -aoE -m1 '^/[A-Za-z0-9_./-]+' | head -1
}
# a path the module reads, as bash finds the file: on Windows below the drive (root_folder)
guest_file() { if on_windows; then echo "/$(drive)$1"; else echo "$1"; fi; }
# Windows: the module's / is the drive bash works on (wap opens an absolute path below /, types/host.wap ROOT_FOLDER),
# so a path Git Bash writes as /<drive>/… reaches it as /…, left so for the module (MSYS_NO_PATHCONV); the module's own
# file wasmtime opens as the host names it
on_windows() { case $(uname -s) in MINGW* | MSYS*) return 0 ;; *) return 1 ;; esac; }
# the current folder's drive, read as POSIX writes it: a sh a Windows program starts holds it as Windows does, D:/a
drive() { cygpath -u "$PWD" | cut -d/ -f2; }
root_folder() { if on_windows; then local drive=$(drive); echo "${drive^^}:\\::/"; else echo /; fi; }
module_path() { if on_windows && [[ $1 == /$(drive)/* ]]; then echo "${1#/$(drive)}"; else echo "$1"; fi; }
host_path() { if on_windows; then cygpath -w "$1"; else echo "$1"; fi; }
