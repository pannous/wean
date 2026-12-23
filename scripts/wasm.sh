#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh build                        the backend and the runtime, what changed of them
#   wasm.sh make <file.lean>             data/lean/programs/program_<name>, which runs its .cwasm, the host's translation of .wasm;
#                                        what nobody provides goes to its .missing
#   wasm.sh run <file.lean> [<argument>…]  build, make and run
#   wasm.sh wean                         the command wean (wean/Command.lean), in data/lean/wean with Lean's library
#   wasm.sh lake                         Lean's lake, beside it, with leanchecker and the tools that it calls
#   wasm.sh kernel                       wean's checker of exported declarations (wean/Kernel/Main.lean), data/lean/programs/kernel
#   wasm.sh seed                         lean and the backend made by themselves until their bytes stay the same, published
#   wasm.sh link <argument>…             what lake takes for clang: makes programs of modules by wean's backend; it compiles no C,
#                                        but what a package's build compiled of its own goes into a library beside the program
#   wasm.sh lean <argument>…             the command wean, called as lean is
set -euo pipefail
tree=$(cd "$(dirname "$0")/.." && pwd)
bin=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$tree/wean/lean-toolchain")/bin
made=$tree/data/lean/programs
host=$tree/data/host/host
# wean's lean and backend are programs that they made themselves. A tree starts with those that the lock names, a line
# each: the program, its release, the hash of its bytes, and the hash of the sources it was made of
seed=$tree/data/lean/seed
LOCK=$tree/wean-programs.lock
SEED_NAME=wean-programs
RELEASES=pannous/wean
# what no published file may hold
PRIVATE='/Users/|/home/[a-z]|gh[pousr]_[A-Za-z0-9]{30,}|sk-(ant|proj)-[A-Za-z0-9_-]{16,}|PRIVATE KEY-----'
export LEAN_PATH=$tree/data/lean/runtime:$made
# what Lean brings and has not made itself: the solver, whose answers are proofs that wean checks, packers, and a script for make
FOREIGN_TOOLS=(cadical leantar llvm-ar leanmake)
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
sourcesOf() { # <program>
	case $1 in
	backend) hashOf "$tree"/wean/Backend/*.lean ;;
	lean) find "$tree/wean" -name '*.lean' | LC_ALL=C sort | xargs cat | shasum -a 256 | cut -d' ' -f1 ;;
	esac
}
fetchSeed() {
	local program release hash sources
	mkdir -p "$seed/bin"
	ln -sfn "$(dirname "$bin")/lib" "$seed/lib"
	while read -r program release hash sources; do
		curl -fsSL --retry 3 "https://github.com/$RELEASES/releases/download/$release/$program.wasm.gz" | gunzip >"$seed/$program.wasm" || { echo "wasm.sh: $program of $release was not fetched" >&2; return 1; }
		[ "$(hashOf "$seed/$program.wasm")" = "$hash" ] || { echo "wasm.sh: $program of $release is not what $LOCK says" >&2; return 1; }
		seedWith "$seed/$program.wasm" "$program" "$sources"
	done <"$LOCK"
}
# a changed backend is only taken if what it writes is a program: a broken one could not make its own successor
TRIAL=Kernel.Main
writesPrograms() {
	[ -f "$tree/data/lean/runtime/${TRIAL/.//}.olean" ] || return 0
	"$host" run "$seed/new.cwasm" "$seed/bin/backend" "$TRIAL" "$seed/trial.wasm" && "$host" compile "$seed/trial.wasm" "$seed/trial.cwasm" ||
		{ echo "wasm.sh: the new backend writes no program; the one before stays" >&2; return 1; }
	rm "$seed"/trial.{wasm,cwasm}
}
seedWith() { # <file.wasm> <program> <hash of its sources>
	"$host" compile "$1" "$seed/new.cwasm"
	[ "$2" != backend ] || writesPrograms || return 1
	[ "$1" -ef "$seed/$2.wasm" ] || cp "$1" "$seed/$2.wasm"
	mv "$seed/new.cwasm" "$seed/bin/$2.cwasm"
	launcher "$seed/bin/$2.cwasm" "$seed/bin/$2"
	echo "$3" >"$seed/$2.sources"
}
backendByItself() { "$seed/bin/backend" Backend.Main "$seed/new.wasm"; }
build() {
	mkdir -p "$made"
	makeHost
	[ -f "$seed/lean.sources" ] && [ -f "$seed/backend.sources" ] || fetchSeed
	bash "$tree/scripts/runtime.sh"
	local sources; sources=$(sourcesOf backend)
	[ "$(cat "$seed/backend.sources")" = "$sources" ] || { backendByItself && seedWith "$seed/new.wasm" backend "$sources" || exit 1; }
}
MOST_ROUNDS=4
# each round makes both programs with those of the round before
makeSeed() {
	local round changed program release
	for ((round = 1; ; round++)); do
		changed=
		build
		backendByItself
		cmp -s "$seed/new.wasm" "$seed/backend.wasm" || { changed=backend; seedWith "$seed/new.wasm" backend "$(sourcesOf backend)"; }
		makeCommand
		cmp -s "$made/program_Command.wasm" "$seed/lean.wasm" || { changed+=" lean"; seedWith "$made/program_Command.wasm" lean "$(sourcesOf lean)"; }
		[ -n "$changed" ] || break
		echo "round $round: other bytes of $changed" >&2
		[ "$round" -lt "$MOST_ROUNDS" ] || { echo "wasm.sh: the programs still make other ones of themselves" >&2; return 1; }
	done
	! LC_ALL=C grep -aqE -e "$PRIVATE" -e "$(git -C "$tree" config user.email)" "$seed"/{lean,backend}.wasm || { echo "wasm.sh: not published, something private is in it" >&2; return 1; }
	release=$SEED_NAME-$(date +%Y-%m-%d)-$(hashOf "$seed"/{lean,backend}.wasm | cut -c1-8)
	for program in lean backend; do
		gzip -9 -n -c "$seed/$program.wasm" >"$seed/$program.wasm.gz"
		echo "$program $release $(hashOf "$seed/$program.wasm") $(sourcesOf "$program")"
	done >"$seed/lock"
	gh release create "$release" "$seed"/{lean,backend}.wasm.gz -R "$RELEASES" --target "$(git -C "$tree" rev-parse origin/main)" --title "$release" \
		--notes "wean's lean and the backend that makes its programs, made by themselves. \`scripts/wasm.sh build\` takes those that wean-programs.lock names."
	mv "$seed/lock" "$LOCK"
	rm "$seed/new.wasm" "$seed"/{lean,backend}.wasm.gz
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
# options of the backend for the next programs
backendOptions=()
translate() { # <module> <program> [<function>]: a module as the program's .cwasm, which runs its main or the function
	"$seed/bin/backend" "${backendOptions[@]}" "$1" "$2.wasm" "${@:3}" 2>"$2.missing" || { cat "$2.missing" >&2; return 1; }
	"$host" compile "$2.wasm" "$2.cwasm"
	launcher "$2.cwasm" "$2"
}
elaborate() { # <file.lean> <module>: into the folder of the programs
	"$seed/bin/lean" -R "$(dirname "$1")" -o "$made/$2.olean" -Dlinter.all=false "$1" >"$made/$2.messages" || { cat "$made/$2.messages" >&2; return 1; }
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
# the command that compiles and runs everything holds the whole library
makeCommand() {
	local backendOptions=(--whole)
	make "$tree/wean/Command.lean"
}
wean() {
	mkdir -p "$home/bin"
	makeCommand
	place "$(nameOf Command.lean)" wean
	ln -sfn "$(dirname "$bin")/lib" "$home/lib"
	ln -sf wean "$home/bin/lean"
	ln -sfn "$(dirname "$bin")/include" "$home/include"
	# where the language server finds the library's sources
	mkdir -p "$home/src"
	ln -sfn "$tree/lean/src" "$home/src/lean"
	local tool
	# the rules of leanmake, which name the archiver of the machine that Lean was released on; the Mac's drops what is no code of its own
	mkdir -p "$home/share/lean"
	sed "s|^LEAN_AR = .*|LEAN_AR = $home/bin/llvm-ar|" "$(dirname "$bin")/share/lean/lean.mk" >"$home/share/lean/lean.mk"
	for tool in "${FOREIGN_TOOLS[@]}"; do [ ! -e "$bin/$tool" ] || ln -sf "$bin/$tool" "$home/bin/$tool"; done
}
# the library as wean's own objects, which its programs only map (wean/Runtime/Image.lean)
makeImage() {
	local sources; sources=$bin\ $(hashOf "$tree"/wean/{Image,Backend/Layout,Runtime/{Image,LongForm,Region}}.lean)
	[ "$(cat "$home/library.image.sources" 2>/dev/null)" = "$sources" ] && [ -f "$home/library.image" ] && return
	make "$tree/wean/Image.lean"
	"$made/$(nameOf Image.lean)" "$home/lib/lean" "$home/library.image"
	echo "$sources" >"$home/library.image.sources"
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
# still that note, a library is the rows of all its notes; a program is made by the backend from the modules that the rows name, the
# first of them its root. Whatever else is given is C that the packages have compiled themselves, or libraries that they ask for.
firstLine() { LC_ALL=C head -n 1 "$1" | LC_ALL=C tr -d '\0'; }
isNote() { [ "$(firstLine "$1")" = "$NOTE" ]; }
isArchive() { case $(firstLine "$1") in '!<arch>' | '!<thin>') ;; *) return 1 ;; esac; }
inArchive() { "$bin/llvm-ar" p "$1"; }
# the rows of an input that is of modules, else it is C's; adds to $rows or $foreign
takeInput() { # <file>
	if isNote "$1"; then rows+=$(tail -n +2 "$1")$'\n'
	elif isArchive "$1" && isNote <(inArchive "$1"); then rows+=$(inArchive "$1" | grep -vxF "$NOTE")$'\n'
	elif isArchive "$1" && [ "$(uname)" = Darwin ]; then foreign+=("-Wl,-force_load,$1")
	elif isArchive "$1"; then foreign+=(-Wl,--whole-archive "$1" -Wl,--no-whole-archive)
	else foreign+=("$1"); fi
}
# a library by its name: Lean's own are part of every program that needs them, others are found in the folders or by the linker of C
takeLibrary() { # <name> <folder>…
	local folder file
	for folder in "$home/lib/lean" "${@:2}"; do
		for file in "$folder/lib$1".{so,dylib}; do
			[ -f "$file" ] || continue
			[ "$folder" = "$home/lib/lean" ] || takeInput "$file"
			return 0
		done
	done
	foreign+=("-l$1")
}
fieldOf() { awk -F '\t' -v kind="$1" -v field="$2" '$1 == kind { print $field }' <<<"$rows"; }
# all C that belongs to a program or a library, in one library of its own beside it. It may use no function of Lean's runtime, for that
# has other objects than C's lean.h says; the linker names those that it lacks
makeForeign() { # <library> <folder>…
	local complete=(-Wl,-z,defs -Wl,--no-as-needed)
	[ "$(uname)" != Darwin ] || complete=("-Wl,-install_name,$1")
	c++ -shared -o "$1" "${complete[@]}" "${@:2}" "${foreign[@]}" && return
	echo "wean: the package's own C, ${foreign[*]}, could not be linked; it may call what the system has, but nothing of Lean's runtime" >&2
	return 1
}
link() {
	local arguments=() inputs=() output= shared= only= argument folders=() libraries=() rows= foreign=() library=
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
		-framework) foreign+=("$1" "$2"); shift ;;
		-Wl,-force_load,*) inputs+=("${1##*,}") ;;
		-*) ;;
		*) inputs+=("$1") ;;
		esac
		shift
	done
	[ ${#inputs[@]} -gt 0 ] || { echo "wean: nothing to compile or link" >&2; return 1; }
	if [ -n "$only" ]; then
		isNote "${inputs[0]}" || { echo "wean: ${inputs[0]} is no module of Lean, and wean compiles no C" >&2; return 1; }
		cp "${inputs[0]}" "$output"
		return
	fi
	for argument in "${inputs[@]}"; do takeInput "$argument"; done
	for argument in "${libraries[@]}"; do takeLibrary "$argument" "${folders[@]}"; done
	if [ -z "$rows" ] && [ -n "$shared" ]; then makeForeign "$output" "${folders[@]/#/-L}"; return; fi
	[ -n "$(fieldOf module 2)" ] || { echo "wean: no module of Lean among ${inputs[*]}, and wean has no part in C" >&2; return 1; }
	while IFS= read -r argument; do [ -z "$argument" ] || foreign+=("$argument"); done < <(fieldOf foreign 2)
	if [ ${#foreign[@]} -gt 0 ]; then
		library=$(cd "$(dirname "$output")" && pwd)/$(basename "$output").foreign
		makeForeign "$library" "${folders[@]/#/-L}"
	fi
	if [ -n "$shared" ]; then
		{
			echo "$NOTE"
			grep '^module' <<<"$rows"
			[ -z "$library" ] || printf 'foreign\t%s\t%s\n' "$library" "$(hashOf "$library")"
		} >"$output"
		return
	fi
	LEAN_PATH=$LEAN_PATH:$(fieldOf module 4 | sort -u | paste -sd : -)
	[ -z "$library" ] || backendOptions+=("--foreign=$library")
	translate "$(fieldOf module 2 | head -n 1)" "$output"
	pack "$output"
	rm -f "$output.wasm" "$output.missing"
}
command=$1; shift
case $command in
build) build ;;
make) make "$1" ;;
start) start "$@" ;;
wean) build; wean; makeImage ;;
kernel) build; translate Kernel.Main "$made/kernel" ;;
seed) makeSeed ;;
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
