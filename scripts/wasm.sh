#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh build                        the backend and the runtime, what changed of them
#   wasm.sh make <file.lean>             data/lean/programs/program_<name>, which runs its .cwasm, the host's translation of .wasm;
#                                        what nobody provides goes to its .missing
#   wasm.sh run <file.lean> [<argument>…]  build, make and run
#   wasm.sh wean                         the command wean (wean/Command.lean), in data/lean/wean with Lean's library
#   wasm.sh lake                         Lean's lake, beside it, with leanchecker and the tools that it calls
#   wasm.sh kernel                       wean's checker of exported declarations (wean/Kernel/Main.lean), data/lean/programs/kernel
#   wasm.sh backend-seed                 the backend made by itself until its bytes stay the same, published as the seed of others
#   wasm.sh link <argument>…             what lake takes for clang: makes programs of modules by wean's backend; there is no C
#   wasm.sh lean <argument>…             the command wean, called as lean is
set -euo pipefail
tree=$(cd "$(dirname "$0")/.." && pwd)
bin=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$tree/wean/lean-toolchain")/bin
made=$tree/data/lean/programs
host=$tree/data/host/host
# the backend is a program that it made itself. A tree starts with the one that the lock names: its release, the hash of
# its bytes, and the hash of the sources it was made of
backend=$tree/data/lean/backend
LOCK=$tree/wean-backend.lock
SEED_NAME=wean-backend
RELEASES=pannous/wean
# what no published file may hold
PRIVATE='/Users/|/home/[a-z]|gh[pousr]_[A-Za-z0-9]{30,}|sk-(ant|proj)-[A-Za-z0-9_-]{16,}|PRIVATE KEY-----'
export LEAN_PATH=$tree/data/lean/runtime:$made
# what Lean brings and has not made itself: the solver, whose answers are proofs that wean checks, and packers
FOREIGN_TOOLS=(cadical leantar llvm-ar)
# the first line of what stands for a module (wean/Runtime/Note.lean)
NOTE='wean: a module of Lean'
# whatever other lean is in PATH
export LEAN_SYSROOT; LEAN_SYSROOT=$(dirname "$bin")

# the module and the files of a program: a name of its own, for a program named init would hide Lean's Init
nameOf() { echo "program_$(basename "$1" .lean)"; }

# wasmtime's C library: unpacked in data/host/wasmtime, else the first one that came with a command wasmtime of PATH
engineFolder() {
	local command folder
	for folder in "$tree/data/host/wasmtime" $(type -ap wasmtime | while read -r command; do dirname "$(dirname "$(readlink -f "$command")")"; done); do
		[ -f "$folder/include/wasmtime.h" ] && { echo "$folder"; return; }
	done
	echo "wasm.sh: no C library of wasmtime (notes/cloud/compare.md)" >&2
	return 1
}
makeHost() {
	local library
	[ "$tree/host/host.c" -nt "$host" ] || return 0
	mkdir -p "$(dirname "$host")"
	library=$(engineFolder) || exit 1
	cc -O2 -Wall -Wextra -Wno-sign-compare -Wno-cast-function-type -std=gnu23 -I"$library/include" "$tree/host/host.c" -L"$library/lib" -lwasmtime -Wl,-rpath,"$library/lib" -lm -lpthread -o "$host"
}
hashOf() { cat "$@" | shasum -a 256 | cut -d' ' -f1; }
backendSources() { hashOf "$tree"/wean/Backend/*.lean; }
# the seed in place of whatever backend there is
fetchBackend() {
	local name hash sources
	read -r name hash sources <"$LOCK"
	mkdir -p "$backend"
	curl -fsSL --retry 3 "https://github.com/$RELEASES/releases/download/$name/backend.wasm.gz" | gunzip >"$backend/new.wasm" || { echo "wasm.sh: $name was not fetched" >&2; return 1; }
	[ "$(hashOf "$backend/new.wasm")" = "$hash" ] || { echo "wasm.sh: $name is not what $LOCK says" >&2; return 1; }
	placeBackend "$sources"
}
placeBackend() { # <hash of its sources>: new.wasm becomes the backend
	"$host" compile "$backend/new.wasm" "$backend/new.cwasm"
	mv "$backend/new.wasm" "$backend/backend.wasm"
	mv "$backend/new.cwasm" "$backend/backend.cwasm"
	launcher "$backend/backend.cwasm" "$backend/backend"
	echo "$1" >"$backend/sources"
}
# the backend made by the one there is
backendByItself() { "$backend/backend" Backend.Main "$backend/new.wasm"; }
build() {
	mkdir -p "$made"
	makeHost
	[ -f "$backend/sources" ] || fetchBackend
	bash "$tree/scripts/runtime.sh"
	local sources; sources=$(backendSources)
	[ "$(cat "$backend/sources")" = "$sources" ] || { backendByItself; placeBackend "$sources"; }
}
MOST_ROUNDS=3
seedBackend() {
	local round name hash
	for ((round = 1; ; round++)); do
		backendByItself
		! cmp -s "$backend/new.wasm" "$backend/backend.wasm" || break
		[ "$round" -lt "$MOST_ROUNDS" ] || { echo "wasm.sh: after $round rounds the backend still makes another one of itself" >&2; return 1; }
		placeBackend "$(backendSources)"
	done
	! LC_ALL=C grep -aqE -e "$PRIVATE" -e "$(git -C "$tree" config user.email)" "$backend/new.wasm" || { echo "wasm.sh: not published, something private is in it" >&2; return 1; }
	hash=$(hashOf "$backend/new.wasm")
	name=$SEED_NAME-$(date +%Y-%m-%d)-${hash:0:8}
	gzip -9 -n -c "$backend/new.wasm" >"$backend/backend.wasm.gz"
	gh release create "$name" "$backend/backend.wasm.gz" -R "$RELEASES" --target "$(git -C "$tree" rev-parse origin/main)" --title "$name" \
		--notes "The backend that makes wean's programs, made by itself. \`scripts/wasm.sh build\` takes the one that wean-backend.lock names."
	rm "$backend/new.wasm" "$backend/backend.wasm.gz"
	echo "$name $hash $(backendSources)" >"$LOCK"
	cat "$LOCK"
}
# a program that can be called: the host with the program's code, and the program's own place as its name
launcher() { # <program.cwasm> <program>
	printf '#!/bin/sh\nexec %q run %q %q "$@"\n' "$host" "$1" "$2" >"$2"
	chmod +x "$2"
}
# the same in one file, for who copies and moves programs: the code stands behind the script
pack() { # <program>
	{ printf '#!/bin/sh\nexec %q run "$0" "$0" "$@"\n' "$host"; cat "$1.cwasm"; } >"$1.packed"
	chmod +x "$1.packed"
	mv "$1.packed" "$1"
	rm "$1.cwasm"
}
translate() { # <module> <program> [<function>]: a module as the program's .cwasm, which runs its main or the function
	"$backend/backend" "$1" "$2.wasm" "${@:3}" 2>"$2.missing" || { cat "$2.missing" >&2; return 1; }
	"$host" compile "$2.wasm" "$2.cwasm"
	launcher "$2.cwasm" "$2"
}
elaborate() { # <file.lean> <module>: into the folder of the programs
	"$bin/lean" -R "$(dirname "$1")" -o "$made/$2.olean" -Dlinter.all=false "$1" >"$made/$2.messages" || { cat "$made/$2.messages" >&2; return 1; }
}
make() { # <file.lean> [<function>]
	local name; name=$(nameOf "$1")
	elaborate "$1" "$name"
	translate "«$name»" "$made/$name" "${@:2}"
}
start() { # <file.lean> <argument>…
	local name; name=$(nameOf "$1"); shift
	unset LEAN_PATH LEAN_SYSROOT
	exec "$made/$name" "$@"
}
# a folder as Lean's own, where the command finds the library from its own place
home=$tree/data/lean/wean
wean() {
	mkdir -p "$home/bin"
	ownCommand Command wean
	ln -sfn "$(dirname "$bin")/lib" "$home/lib"
	ln -sf wean "$home/bin/lean"
	ln -sfn "$(dirname "$bin")/include" "$home/include"
	# where the language server finds the library's sources
	mkdir -p "$home/src"
	ln -sfn "$tree/lean/src" "$home/src/lean"
	local tool
	for tool in "${FOREIGN_TOOLS[@]}"; do [ ! -e "$bin/$tool" ] || ln -sf "$bin/$tool" "$home/bin/$tool"; done
}
# beside wean, for the programs of Lean find each other by their place
ownCommand() { # <file of wean> <name> [<function>]
	make "$tree/wean/$1.lean" "${@:3}"
	place "$(nameOf "$1")" "$2"
}
place() { # <program> <name>
	mv "$made/$1.cwasm" "$home/bin/$2.cwasm"
	launcher "$home/bin/$2.cwasm" "$home/bin/$2"
}
# what lake calls for a compiler and linker of C. A note (wean/Runtime/Note.lean) stands for the C of a module, and compiled it is
# still that note, a library is all its notes in one; a program is made by the backend from the modules that the notes name, the first of them its root.
# a library by its name: Lean's own are part of every program that needs them, others are found in the folders
findLibrary() { # <name> <folder>…; adds to $inputs
	local folder file
	for folder in "$home/lib/lean" "${@:2}"; do
		for file in "$folder/lib$1".{so,dylib}; do
			[ -f "$file" ] || continue
			[ "$folder" = "$home/lib/lean" ] || inputs+=("$file")
			return
		done
	done
	echo "wean: there is no library for -l$1" >&2
	return 1
}
link() {
	local arguments=() inputs=() output= shared= only= argument folders=() libraries=()
	for argument in "$@"; do
		# a file of arguments, one a line, in quotes
		if [[ $argument == @* ]]; then
			while IFS= read -r argument; do arguments+=("$argument"); done < <(sed 's/^"\(.*\)"$/\1/;s/\\\(.\)/\1/g' "${argument#@}")
		else arguments+=("$argument"); fi
	done
	set -- "${arguments[@]}"
	while [ $# -gt 0 ]; do
		case $1 in
		-o) output=$2; shift ;;
		-c) only=yes ;;
		-shared) shared=yes ;;
		-L) folders+=("$2"); shift ;;
		-L*) folders+=("${1#-L}") ;;
		-l*) libraries+=("${1#-l}") ;;
		-I | -isystem | --sysroot) shift ;;
		-*) ;;
		*) inputs+=("$1") ;;
		esac
		shift
	done
	[ ${#inputs[@]} -gt 0 ] || { echo "wean: nothing to compile or link" >&2; return 1; }
	for argument in "${libraries[@]}"; do findLibrary "$argument" "${folders[@]}" || return 1; done
	for argument in "${inputs[@]}"; do
		[ "$(head -n 1 "$argument" | tr -d '\0')" = "$NOTE" ] || { echo "wean: $argument is no module of Lean, and wean has no part in C" >&2; return 1; }
	done
	[ -z "$only" ] || { cp "${inputs[0]}" "$output"; return; }
	[ -z "$shared" ] || { { echo "$NOTE"; tail -q -n +2 "${inputs[@]}"; } >"$output"; return; }
	LEAN_PATH=$LEAN_PATH:$(awk 'FNR % 4 == 0' "${inputs[@]}" | sort -u | paste -sd : -)
	translate "$(sed -n 2p "${inputs[0]}")" "$output"
	pack "$output"
	rm -f "$output.wasm" "$output.missing"
}
command=$1; shift
case $command in
build) build ;;
make) make "$1" ;;
start) start "$@" ;;
wean) build; wean ;;
kernel) build; translate Kernel.Main "$made/kernel" ;;
backend-seed) build; seedBackend ;;
lake)
	build
	translate LakeMain "$made/lake"
	place lake lake
	translate LeanChecker "$made/leanchecker"
	place leanchecker leanchecker
	ownCommand CompileModule leanir CompileModule.main
	for tool in clang leanc; do
		rm -f "$home/bin/$tool"
		printf '#!/bin/sh\nexec bash %q link "$@"\n' "$tree/scripts/wasm.sh" >"$home/bin/$tool"
		chmod +x "$home/bin/$tool"
	done
	;;
link) link "$@" ;;
lean) unset LEAN_PATH LEAN_SYSROOT; exec "$home/bin/wean" "$@" ;;
run) build; make "$1"; start "$@" ;;
*) sed -n '2,14p' "$0" >&2; exit 2 ;;
esac
