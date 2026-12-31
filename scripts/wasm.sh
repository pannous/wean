#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh build                        the backend and the runtime, what changed of them
#   wasm.sh make <file.lean>             data/lean/programs/program_<name>, which runs its .cwasm, the host's translation of .wasm;
#                                        what nobody provides goes to its .missing. It is made on the command wean if that is current
#   wasm.sh run <file.lean> [<argument>…]  build, make and run
#                                        make and run take --name <name> before the file: the program is program_<name>
#                                        make and kernel take --counted: then the program is whole in itself, counts its steps and how deep its
#                                        calls go, and takes how many steps and pages of memory it may have before its own arguments
#   wasm.sh wean                         the command wean (wean/Command.lean), in data/lean/wean with Lean's library, lake and the tools; it
#                                        takes the place of the one before when all of it is there
#   wasm.sh lake                         Lean's lake in it, with leanchecker, leanir and leanc, unless they are made of the sources as they are
#   wasm.sh current wean|lake            whether that command was made of the sources as they are; it makes nothing
#   wasm.sh library [<target of lake>…]  Lean's library from its source by wean's lake and lean, in data/lean/library;
#                                        wean takes it, once it is whole, instead of the installed one
#   wasm.sh kernel                       wean's checker of exported declarations (wean/Kernel/Main.lean), data/lean/programs/kernel[-wide][-counted]
#   wasm.sh seed                         lean, lake and the backend made by themselves until their bytes stay the same, published
#   wasm.sh link <argument>…             what lake takes for clang: makes programs of modules by wean's backend; it compiles no C,
#                                        but what a package's build compiled of its own goes into a library beside the program
#   wasm.sh relink <program>             a program or library of link's made anew, for another wean than it was made on
#   wasm.sh ar <argument>…               what lake takes for the archiver
#   wasm.sh lean <argument>…             the command wean, called as lean is
#   wasm.sh package                      all that wean needs in one folder below data/lean/package, for machines without
#                                        this tree and without an installed Lean
#   wasm.sh archive                      that folder as one file beside it, if nothing private is in it
#   wasm.sh notes <release>              what a release of that file says of it
#   wasm.sh publish [<index>]            the folder as a release, with an index of certificates that wean signed, if one is named
# lean, lake and all that stands on them have addresses of 64 bits, other programs of 32 (notes/address-width.md). A program of make or
# run gets 64 with --wide, one of link with -m64. With --narrow, before the command or behind it, all is of a wean whose own
# addresses have 32 bits, in a place of its own, data/lean/narrow
set -eo pipefail
# the Mac's own bash takes an empty list for a name without a value
[ "${BASH_VERSINFO[0]}" -lt 5 ] || set -u
tree=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed 's/.*:v//' "$tree/wean/lean-toolchain")
bin=$HOME/.elan/toolchains/leanprover--lean4---v$version/bin
source=$tree/lean/src
# it runs the seed and what is made without a wean; each wean has one of its own
host=$tree/data/host/host
# wean's lean, lake and backend are programs that they made themselves. A tree starts with those that the lock names, a line
# each: the program, its release, the hash of its bytes, and the hash of the sources it was made of
seed=$tree/data/lean/seed
# whose addresses have this width, so that every machine can start
SEED_WIDTH=narrow
LOCK=$tree/wean-programs.lock
SEED_NAME=wean-programs
RELEASES=pannous/wean
# what no published file may hold
PRIVATE='/Users/|/home/[a-z][A-Za-z0-9._-]*|gh[pousr]_[A-Za-z0-9]{30,}|sk-(ant|proj)-[A-Za-z0-9_-]{16,}|PRIVATE KEY-----'
# How wide addresses are is a closed choice, narrow or wide: those of a wean with all that stands on it, and those of any other program,
# unless it asks for another width (wean/Backend/Layout.lean). What is made for a width lies below a folder of its own, of the tree or
# of a package, and that of the default one needs no name
WEAN_WIDTH=wide
PROGRAM_WIDTH=narrow
bitsOf() { case $1 in narrow) echo 32 ;; wide) echo 64 ;; esac; }
below() { echo "data/lean$([ "$1" = "$WEAN_WIDTH" ] || echo "/$1")"; } # <width>
# wean's own modules, elaborated for a width
modulesOf() { echo "$tree/$(below "$1")/modules"; } # <width>
# of which wean the commands are; with it the place of its modules and of the programs that are made, and a folder as Lean's own, where the
# command finds the library from its own place
useWidth() { # <width>
	local here
	width=$1
	widthOptions=()
	[ "$width" = "$WEAN_WIDTH" ] || widthOptions=("--$width")
	here=$tree/$(below "$width")
	modules=$here/modules
	made=$here/programs
	home=$(homeIn "$here")
	export LEAN_PATH=$modules:$made
}
# by its true place, for by that the library's image knows its files; in a package it is a link
homeIn() { if [ -d "$1/wean" ]; then (cd "$1/wean" && pwd -P); else echo "$1/wean"; fi; }
useWidth "$WEAN_WIDTH"
# what the next program asks for, if it asks
asked=
# what Lean's build takes from elsewhere too, at its versions (lean/CMakeLists.txt): the solver, whose answers are proofs that wean
# checks, and the packer of modules for lake's cache
tools=$tree/data/lean/tools
SOLVER_SOURCE=https://github.com/arminbiere/cadical
SOLVER_RELEASE=rel-2.1.2
SOLVER_COMMIT=3ff42f04384489916f017acd6d5e7cbfa7257be7
PACKER_RELEASE=v0.1.20
PACKER_RELEASES=https://github.com/digama0/leangz/releases/download/$PACKER_RELEASE
PACKER_HASHES='aarch64-apple-darwin 8729d67038b3444b778609a13c26187f512bf89c76ebfd4a607370300cba3ddb
aarch64-unknown-linux-musl aa84767faad11c42cdd2462321c7d3667a8e17e3f03fed54324261eb4cb5daff
x86_64-apple-darwin c4fd3b4fcf15dee4744f4e2e4ae4d77826bd6814e609a9f9445eda3f3c6a6ff8
x86_64-unknown-linux-musl 1789878731efbd6eb56515dbe511f7836547defde237cf5e4b29e78eaedaeb86'
# Lean's library as wean makes it: its build's folder, and the module whose file is there last
library=$tree/data/lean/library
LIBRARY_DONE=$library/whole
# what the backend writes of the command wean, for programs that are made on it
LIBRARY_INDEX=library.index
# what else makes and starts programs, in a wean's folder: its host, its backend, and this script
OWN=lib/wean
# what the build of Lean's release gives lean (lean/stage0/src/stdlib_flags.h, lean/src/CMakeLists.txt)
LIBRARY_OPTIONS=(-Dinterpreter.prefer_native=false -Dinternal.parseQuotWithCurrentStage=true -Dpp.rawOnError=true)
# what leanc calls, as in Lean's release (lean/script/prepare-llvm-macos.sh); by that name wean has its own linker
LEANC_COMPILER=ROOT/bin/clang
MAKE_OPTIONS='-DwarningAsError=true -Dinterpreter.prefer_native=false -Dpp.rawOnError=true -s40000'
# how many modules at once: the Mac is shared
case $(uname) in Darwin) BUILDERS=4 ;; *) BUILDERS=$(nproc) ;; esac
# the libraries of C's Lean, whose modules and functions every program of wean has
LEAN_LIBRARIES=' Init Init_shared Std Lean Lake Lake_shared LeanIR Leanc LeanChecker leancpp leanmanifest leanrt leanshared leanshared_1 leanshared_2 '
# those of them that programs load while they run
LOADED_LIBRARIES='Init_shared Lake_shared leanshared leanshared_1 leanshared_2'
case $(uname) in Darwin) SHARED=dylib ;; *) SHARED=so ;; esac
# the first line of what stands for a module (wean/Runtime/Note.lean)
NOTE='wean: a module of Lean'
# the first line of the C that Lean writes (lean/src/Lean/Compiler/LCNF/EmitC.lean)
C_OF_LEAN='// Lean compiler output'
# where Lean's modules are, below lib/lean: wean's own once all are made. Whatever other lean is in PATH
if [ -f "$LIBRARY_DONE" ]; then LEAN_SYSROOT=$library; else LEAN_SYSROOT=$(dirname "$bin"); fi
export LEAN_SYSROOT
# the oldest system of the Mac that the programs made of C run on
OLDEST_MAC=13.0
# and of Linux: its C library
OLDEST_GLIBC=2.28
# the processor that host/host.c makes code for, and what wasmtime may ask of it; it notes that within the first bytes of the code
NOTED_BYTES=65536
case $(uname)-$(uname -m) in
*-x86_64)
	OLDEST_PROCESSOR='x86-64-v2 or later (since about 2009)'
	OLDEST_PARTS=' has_cmpxchg16b has_popcnt has_sse3 has_sse41 has_sse42 has_ssse3 '
	;;
Darwin-arm64)
	OLDEST_PROCESSOR='M1 or later'
	OLDEST_PARTS=' has_lse '
	;;
Linux-aarch64)
	OLDEST_PROCESSOR='armv8-a or later (all ARM processors of 64 bits, a Raspberry Pi 4 too)'
	OLDEST_PARTS=' '
	;;
*) echo "wasm.sh: no processor is named for the machine code of $(uname) on $(uname -m)" >&2; exit 1 ;;
esac

# the module and the files of a program: a name of its own, for a program named init would hide Lean's Init
givenName=
nameOf() { echo "program_${givenName:-$(basename "$1" .lean)}"; }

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
	MACOSX_DEPLOYMENT_TARGET=$OLDEST_MAC cc -O2 -Wall -Wextra -Wno-sign-compare -Wno-cast-function-type -std=gnu23 -I"$library/include" "$tree/host/host.c" -L"$library/lib" -lwasmtime -Wl,-rpath,"$library/lib" -lm -lpthread -ldl -o "$host.new" || return 1
	mv "$host.new" "$host"
}
# Linux has the one, the Mac the other
sha256() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1; }
hashOf() { cat "$@" | sha256; }
sourcesOf() { # <program>
	case $1 in
	backend) hashOf "$tree"/wean/{Backend/*,Runtime/Note}.lean ;;
	lean | lake) find "$tree/wean" -name '*.lean' | LC_ALL=C sort | xargs cat | sha256 ;;
	esac
}
fetchSeed() {
	local program release hash sources
	mkdir -p "$seed/bin"
	while read -r program release hash sources; do
		curl -fsSL --retry 3 "https://github.com/$RELEASES/releases/download/$release/$program.wasm.gz" | gunzip >"$seed/$program.wasm" || { echo "wasm.sh: $program of $release was not fetched" >&2; return 1; }
		[ "$(hashOf "$seed/$program.wasm")" = "$hash" ] || { echo "wasm.sh: $program of $release is not what $LOCK says" >&2; return 1; }
		seedWith "$seed/$program.wasm" "$program" "$sources" || return 1
	done <"$LOCK"
	hashOf "$host" >"$seed/host"
}
haveSeed() {
	local program _
	makeHost || return 1
	while read -r program _; do [ -f "$seed/$program.sources" ] || { fetchSeed || return 1; break; }; done <"$LOCK"
	# another host may refuse the machine code that the one before made
	if [ "$(cat "$seed/host" 2>/dev/null)" != "$(hashOf "$host")" ]; then
		while read -r program _; do "$host" compile "$seed/$program.wasm" "$seed/bin/$program.cwasm" || return 1; done <"$LOCK"
		hashOf "$host" >"$seed/host"
	fi
	ln -sfn "$LEAN_SYSROOT/lib" "$seed/lib"
}
# a changed backend is only taken if what it writes is a program: a broken one could not make its own successor
TRIAL=wean.Kernel.Main
writesPrograms() {
	[ -f "$modules/${TRIAL//.//}.olean" ] || return 0
	"$host" run "$seed/new.cwasm" "$seed/bin/backend" "--runtime=$modules" "$TRIAL" "$seed/trial.wasm" >/dev/null && "$host" compile "$seed/trial.wasm" "$seed/trial.cwasm" ||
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
backendByItself() {
	if [[ $("$seed/bin/backend" 2>&1) != *--runtime=* ]]; then byBackendBefore; return; fi
	asked=$SEED_WIDTH backend wean.Backend.Main "$seed/new.wasm"
}
# TODO goes with the next seed: the backend that the lock names has no option for the runtime and looks in LEAN_PATH for the parts of the runtime, by names without `wean`
byBackendBefore() {
	local names=$seed/names
	mkdir -p "$names/Runtime/Uv"
	cat >"$names/Names.lean" <<-'LEAN'
		import Lean
		open Lean
		/-- Modules that only import the parts. -/
		def main (words : List String) : IO Unit := do
		  let folder :: parts := words | return
		  for part in parts do
		    let part := part.toName
		    saveModuleData (modToFilePath folder part "olean") part
		      { isModule := false, imports := #[{ module := `wean ++ part }], constNames := #[], constants := #[], extraConstNames := #[], entries := #[] }
	LEAN
	"$seed/bin/lean" --run "$names/Names.lean" "$names" $(grep -oE '\(`wean\.Runtime[A-Za-z.]*' "$tree/wean/Backend/Main.lean" | cut -d. -f2-)
	LEAN_PATH=$names:$LEAN_PATH "$seed/bin/backend" wean.Backend.Main "$seed/new.wasm"
}
# what each command starts with: the seed, and wean's own modules for its width and for those of what is to be made
build() { # <width>…
	local wanted=$width each sources
	useWidth "$SEED_WIDTH"
	mkdir -p "$made"
	haveSeed || exit 1
	bash "$tree/scripts/runtime.sh" "$SEED_WIDTH"
	sources=$(sourcesOf backend)
	[ "$(cat "$seed/backend.sources")" = "$sources" ] || { backendByItself && seedWith "$seed/new.wasm" backend "$sources" || exit 1; }
	useWidth "$wanted"
	mkdir -p "$made"
	for each in "$@"; do [ "$each" = "$SEED_WIDTH" ] || bash "$tree/scripts/runtime.sh" "$each"; done
}
private() { # what is private anywhere, and the address of who builds, if git knows one
	local address; address=$(git -C "$tree" config user.email || true)
	echo "$PRIVATE${address:+|$address}"
}
MOST_ROUNDS=4
# each round makes both programs with those of the round before
makeSeed() {
	local round changed program release asked=$SEED_WIDTH
	useWidth "$SEED_WIDTH"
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
	translate LakeMain "$made/lake"
	seedWith "$made/lake.wasm" lake "$(sourcesOf lake)"
	! LC_ALL=C grep -aqE "$(private)" "$seed"/{lean,backend,lake}.wasm || { echo "wasm.sh: not published, something private is in it" >&2; return 1; }
	release=$SEED_NAME-$(date +%Y-%m-%d)-$(hashOf "$seed"/{lean,backend,lake}.wasm | cut -c1-8)
	for program in lean backend lake; do
		gzip -9 -n -c "$seed/$program.wasm" >"$seed/$program.wasm.gz"
		echo "$program $release $(hashOf "$seed/$program.wasm") $(sourcesOf "$program")"
	done >"$seed/lock"
	gh release create "$release" "$seed"/{lean,backend,lake}.wasm.gz -R "$RELEASES" --target "$(git -C "$tree" rev-parse origin/main)" --title "$release" \
		--notes "wean's lean and lake and the backend that makes its programs, made by themselves. \`scripts/wasm.sh build\` takes those that wean-programs.lock names."
	mv "$seed/lock" "$LOCK"
	rm "$seed/new.wasm" "$seed"/{lean,backend,lake}.wasm.gz
	cat "$LOCK"
}
# a program that can be called: the host with the program's code, and the program's own place as its name. What was linked for another
# wean, itself or a library that it loads, the host has linked anew by this script
launcher() { # <program.cwasm> <program>
	local limits= taken=
	[ -z "$counted" ] || limits=' --steps "$steps" --pages "$pages"' taken=$'steps=$1 pages=$2\nshift 2\n'
	printf '#!/bin/sh\n%sexec %s%s %q %q "$@"\n' "$taken" "$(runs)" "$limits" "$1" "$2" >"$2"
	chmod +x "$2"
}
# each wean has its host, for one that changes would refuse the programs that are there
hostOfNext() { if [ -n "$base" ]; then echo "$home/$OWN/host"; else echo "$host"; fi; }
runs() { printf '%q run' "$(hostOfNext)"; [ -z "$base" ] || printf ' --on %q --linker %q' "$base" "$home/$OWN/linker"; }
# one of wean's own, which finds all from its own place, so that wean's folder may be moved
place() { # <program> <name>
	mv "$1.cwasm" "$home/bin/$2.cwasm"
	cat >"$home/bin/$2" <<-LAUNCHER
		#!/bin/sh
		here=\$(readlink -f "\$0"); here=\${here%/*}
		exec "\$here/../$OWN/host" run --on "\$here/wean.cwasm" --linker "\$here/../$OWN/linker" "\$here/$2.cwasm" "\$here/$2" "\$@"
	LAUNCHER
	chmod +x "$home/bin/$2"
}
# a command of this script, by its place in wean's folder
callsThis() { # <file> <way from there to wean's own> [<command>]
	printf '#!/bin/sh\nhere=$(readlink -f "$0")\nexec bash "${here%%/*}/%s/scripts/wasm.sh" %s "$@"\n' "$2" "${widthOptions[*]}${widthOptions:+ }${3:-}" >"$home/$1"
	chmod +x "$home/$1"
}
# the same in one file, for who copies and moves programs: behind the script stand the program's rows as comments, and then the code
pack() { # <program>
	{
		printf '#!/bin/sh\n[ -x %q ] || { echo "Error: the wean that this program was made on is gone: remove $0 and make it again" >&2; exit 127; }; ' "$(hostOfNext)"
		printf 'exec %s "$0" "$0" "$@"\n' "$(runs)"
		sed 's/^/#/' <<<"$rows"
		cat "$1.cwasm"
	} >"$1.packed"
	chmod +x "$1.packed"
	mv "$1.packed" "$1"
	rm "$1.cwasm"
}
# options of the backend for the next programs
backendOptions=()
# whether they count what they take
counted=
# the command wean holds all of Lean's modules, compiled, and has an index of them. The next programs are made on it if they need these
# modules, and hold only their own
base=
onLibrary() {
	[ -f "$home/$LIBRARY_INDEX" ] || { echo "wasm.sh: no $home/$LIBRARY_INDEX (wasm.sh wean)" >&2; return 1; }
	base=$home/bin/wean.cwasm
}
# whether nothing that wean was made of is newer: what is tried out is not on a library of the state before
libraryIsCurrent() { [ -f "$home/$LIBRARY_INDEX" ] && [ -z "$(find "$modules" "$seed/bin/backend.cwasm" -type f -newer "$home/$LIBRARY_INDEX" | head -n 1)" ]; }
# what a command was made of: wean's sources, what makes programs of them, and Lean's library
commandSources() { echo "$LEAN_SYSROOT $(sourcesOf lean) $(hashOf "$tree"/host/host.c "$tree"/scripts/{wasm,runtime}.sh "$tree/wean/lean-toolchain")"; }
madeOf() { echo "$home/$1.sources"; } # <command>
isCurrent() { [ "$(cat "$(madeOf "$1")" 2>/dev/null)" = "$(commandSources)" ]; } # <command>
# writes a program of the width that it asks for, but one that needs the library gets that of the library; says which it was. That of a
# wean finds the mapped library by its name
backend() { # [<option>…] <module> <program.wasm> [<function>]
	local wanted=${asked:-$PROGRAM_WIDTH} options=() own=$home/$OWN/backend.cwasm
	case $wanted in narrow) ;; wide) options=(--wide) ;; esac
	options+=("--runtime=$(modulesOf "$wanted")")
	if [ -n "$base" ]; then
		options+=("--on=$home/$LIBRARY_INDEX" "--runtime-on=$modules")
		[ ! -f "$own" ] || { LEAN_SYSROOT=$home "$home/$OWN/host" run --on "$base" "$own" "$home/bin/wean" "${options[@]}" "$@"; return; }
	fi
	"$seed/bin/backend" "${options[@]}" "$@"
}
# a module as the program's .cwasm, which runs its main or the function. What the backend says goes to $answer: the width of a program, of
# what programs load the memory that its data take
answer=
translate() { # <module> <program> [<function>]
	answer=$(backend "${backendOptions[@]}" "$1" "$2.wasm" "${@:3}" 2>"$2.missing") || { cat "$2.missing" >&2; return 1; }
	"$(hostOfNext)" compile ${counted:+--counted} "$2.wasm" "$2.cwasm" && launcher "$2.cwasm" "$2"
}
elaborate() { # <file.lean> <module>: into the folder of the programs
	LEAN_PATH=$(modulesOf "${asked:-$PROGRAM_WIDTH}"):$made "$seed/bin/lean" -R "$(dirname "$1")" -o "$made/$2.olean" -Dlinter.all=false "$1" >"$made/$2.messages" ||
		{ cat "$made/$2.messages" >&2; return 1; }
}
IMPORTS_OWN='^(public |meta )*import (all )?wean\.'
make() { # <file.lean> [<function>]
	local name; name=$(nameOf "$1")
	elaborate "$1" "$name"
	translate "«${name}»" "$made/$name" "${@:2}"
	# wean's own modules are others for each width
	[ "$answer" = "${asked:-$PROGRAM_WIDTH}" ] || ! grep -qE "$IMPORTS_OWN" "$1" ||
		{ echo "wasm.sh: $1 imports modules of wean's own and Lean, so it has $answer addresses: ask for them with --$answer" >&2; return 1; }
	tellAgainstWish "$1" "$answer"
}
# a program that asked for one width and has the other
tellAgainstWish() { # <program> <its width>
	[ -z "$asked" ] || [ "$asked" = "$2" ] ||
		echo "wean: $1 has addresses of $(bitsOf "$2") bits, not of $(bitsOf "$asked") as it asks: it stands on Lean's own library, which this wean has compiled for $(bitsOf "$2")" >&2
}
start() { # <file.lean> <argument>…
	local name; name=$(nameOf "$1"); shift
	unset LEAN_PATH LEAN_SYSROOT
	exec "$made/$name" "$@"
}
# the command that compiles and runs everything holds the whole library
makeCommand() {
	local backendOptions=(--whole "--library=$made/$LIBRARY_INDEX") base= asked=$width
	make "$tree/wean/Command.lean"
}
makeSolver() {
	local folder=$tools/source/cadical own=
	[ ! -x "$tools/cadical" ] || return 0
	[ -d "$folder" ] || git -c advice.detachedHead=false clone -q --depth 1 -b "$SOLVER_RELEASE" "$SOLVER_SOURCE" "$folder"
	[ "$(git -C "$folder" rev-parse HEAD)" = "$SOLVER_COMMIT" ] || { echo "wasm.sh: $folder is not $SOLVER_COMMIT" >&2; return 1; }
	# not every Linux has a library of C++
	[ "$(uname)" = Darwin ] || own='-static-libstdc++ -static-libgcc'
	# its rules put the program two folders up
	MACOSX_DEPLOYMENT_TARGET=$OLDEST_MAC command make -C "$folder" -j "$BUILDERS" -f "$source/cadical.mk" CXXFLAGS=-DNCLOSEFROM LDFLAGS="$own" >"$tools/cadical.log" 2>&1 || { tail "$tools/cadical.log" >&2; return 1; }
}
makePacker() {
	local machine name hash
	[ ! -x "$tools/leantar" ] || return 0
	machine=$(uname -m | sed s/arm64/aarch64/)-$(case $(uname) in (Darwin) echo apple-darwin ;; (*) echo unknown-linux-musl ;; esac)
	name=leantar-$PACKER_RELEASE-$machine
	hash=$(awk -v machine="$machine" '$1 == machine { print $2 }' <<<"$PACKER_HASHES")
	[ -n "$hash" ] || { echo "wasm.sh: no leantar for $machine" >&2; return 1; }
	curl -fsSL --retry 3 "$PACKER_RELEASES/$name.tar.gz" -o "$tools/$name.tar.gz"
	[ "$(hashOf "$tools/$name.tar.gz")" = "$hash" ] || { echo "wasm.sh: $name is not what it was" >&2; return 1; }
	tar -xzf "$tools/$name.tar.gz" -C "$tools/source"
	mv "$tools/source/$name/leantar" "$tools/leantar"
}
# the headers for a package's own C; without mimalloc, which only Lean's runtime needs
makeHeaders() {
	local headers=$home/include/lean major minor patch
	mkdir -p "$headers"
	IFS=. read -r major minor patch <<<"$version"
	ln -sf "$source"/include/lean/* "$headers"
	sed -e "s|@LEAN_VERSION_MAJOR@|$major|;s|@LEAN_VERSION_MINOR@|$minor|;s|@LEAN_VERSION_PATCH@|$patch|;s|@LEAN_VERSION_IS_RELEASE@|1|" \
		-e "s|@LEAN_VERSION_STRING@|$version|;s|@LEAN_MANUAL_ROOT@|https://lean-lang.org/doc/reference/$version/|" \
		-e "s|@LEAN_PLATFORM_TARGET@|wasm$(bitsOf "$width")-wean|;s|@[A-Z_]*@||" "$source/version.h.in" >"$headers/version.h"
	sed 's|@LEAN_IS_STAGE0@|#define LEAN_IS_STAGE0 0|;s|@[A-Z_]*@||' "$source/config.h.in" >"$headers/config.h"
}
makeLibrary() { # [<target of lake>…]
	local options
	mkdir -p "$library"/{leanc,lib/lean}
	rm -f "$LIBRARY_DONE"
	# with those of the seed, which need no library: nothing else has to be there before
	LEAN_SYSROOT=$library
	haveSeed
	sed "s|@LEANC_CC@|$LEANC_COMPILER|" "$source/Leanc.lean" >"$library/leanc/Leanc.lean"
	options=$(printf ', "%s"' "${LIBRARY_OPTIONS[@]}")
	sed -e 's|\${CMAKE_BUILD_TYPE_TOML}|release|;s|\${LAKE_ARTIFACT_CACHE_TOML}|false|' \
		-e "s|\\\${CMAKE_BINARY_DIR}|$library|;s|\\\${LEAN_SOURCE_DIR}|$source|;s|\\\${LEAN_EXTRA_OPTS_TOML}|${options#, }|" \
		-e "s|^srcDir = \"lake\"|srcDir = \"$source/lake\"|" \
		-e 's|^defaultFacets = .*|defaultFacets = ["leanArts"]|;/^weakLeanArgs = .*--plugin/d;s|\${[A-Z_]*}||g' "$source/lakefile.toml.in" >"$library/lakefile.toml"
	(unset LEAN_PATH LEAN_SYSROOT; cd "$library" && LEAN_NUM_THREADS=$BUILDERS nice "$seed/bin/lake" build "$@")
	[ $# -eq 0 ] || return 0
	touch "$LIBRARY_DONE"
}
# the folder of the library beside wean: links to all that Lean's has, but the libraries that programs load are wean's own. Lake gives lean
# these files; their names say what modules they stand for (wean/Runtime/Library.lean)
placeLibrary() {
	local file name
	mkdir -p "$home/lib/lean"
	for file in "$LEAN_SYSROOT"/lib/* "$LEAN_SYSROOT"/lib/lean/*; do
		name=${file#"$LEAN_SYSROOT/lib/"}
		[ "$name" = lean ] || isLoaded "$name" || ln -sfn "$file" "$home/lib/$name"
	done
	for name in $LOADED_LIBRARIES; do echo "$NOTE" >"$home/lib/lean/lib$name.$SHARED"; done
}
isLoaded() { # <path in lib>
	local name=${1#lean/lib}
	[[ " $LOADED_LIBRARIES " == *" ${name%."$SHARED"} "* ]]
}
# Lake's modules are not in the command, so theirs has the code. It is made with wean and moves with it, so it tells nothing
makeLoadedLake() {
	local backendOptions=()
	packPlugin Lake "$home/lib/lean/libLake_shared.$SHARED" "$(ofWidth)"
}
# all of a wean, in the folder $home, which is empty; `before`: the folder of the one that is there
makeHome() { # <before>
	mkdir -p "$home"/{bin,"$OWN"/scripts,share/lean,src} "$tools/source"
	cp "$host" "$home/$OWN/host"
	# in a package this script itself stands there
	printf '#!/bin/sh\nexec bash %q "$@"\n' "$tree/scripts/wasm.sh" >"$home/$OWN/scripts/wasm.sh"
	callsThis "$OWN/linker" .
	callsThis bin/llvm-ar "../$OWN" ar
	callsThis bin/clang "../$OWN" link
	makeCommand
	place "$made/$(nameOf Command.lean)" wean
	mv "$made/$LIBRARY_INDEX" "$home"
	ln -s wean "$home/bin/lean"
	placeLibrary
	onLibrary
	asked=$width translate wean.Backend.Main "$made/backend"
	mv "$made/backend.cwasm" "$home/$OWN"
	makeImage "$1"
	makeHeaders
	# where the language server finds the library's sources
	ln -s "$source" "$home/src/lean"
	sed -e "s|@CMAKE_AR@|\$(dir \$(lastword \$(MAKEFILE_LIST)))../../bin/llvm-ar|;s|@LEAN_EXTRA_MAKE_OPTS@|$MAKE_OPTIONS|;s|@LEAN_PATH_SEPARATOR@|:|;s|@CMAKE_SYSTEM_NAME@|$(uname)|" \
		"$source/lean.mk.in" >"$home/share/lean/lean.mk"
	ln -s "$source/bin/leanmake" "$home/bin/leanmake"
	makeSolver
	makePacker
	ln -s "$tools"/{cadical,leantar} "$home/bin"
	makeTools
}
# in a package nobody can make it
IMAGE_ANEW='scripts/wasm.sh wean, or by unpacking wean once more with the whole times of its files'
# the library as wean's own objects, which its programs only map (wean/Runtime/Image.lean)
makeImage() { # <folder of the wean before>
	local sources image=library.image
	sources=$LEAN_SYSROOT/lib\ $(hashOf "$tree"/wean/{Image,ImageMaker,Backend/Layout,Runtime/{Image,LongForm,Region}}.lean)
	if [ "$(cat "$1/$image.sources" 2>/dev/null)" = "$sources" ] && [ -f "$1/$image" ]; then ln "$1/$image" "$home"
	else
		asked=$width make "$tree/wean/Image.lean"
		"$made/$(nameOf Image.lean)" "$home/lib/lean" "$home/$image" "$IMAGE_ANEW"
	fi
	echo "$sources" >"$home/$image.sources"
}
# beside wean, for the programs of Lean find each other by their place
ownCommand() { # <file of wean> <name> [<function>]
	asked=$width make "$tree/wean/$1.lean" "${@:3}"
	place "$made/$(nameOf "$1")" "$2"
}
commandOfLean() { # <module> <name>
	translate "$1" "$made/$2"
	place "$made/$2" "$2"
}
# what lake calls for a compiler and linker of C. A note (wean/Runtime/Note.lean) stands for the C of a module, and compiled it is
# still that note, an archive or a library is the rows of all its notes; a program is made by the backend from the modules that the rows name, the
# first of them its root. Whatever else is given is C that the packages have compiled themselves, or libraries that they ask for.
firstLine() { LC_ALL=C head -n 1 "$1" | LC_ALL=C tr -d '\0'; }
isNote() { [ "$(firstLine "$1")" = "$NOTE" ]; }
isCOfLean() { [ "$(firstLine "$1")" = "$C_OF_LEAN" ] && [ -f "$(setupOf "$1")" ]; }
# what lake told Lean of the module that it wrote this C for
setupOf() { echo "${1%.c}.setup.json"; } # <file.c>
isArchive() { case $(firstLine "$1") in '!<arch>' | '!<thin>') ;; *) return 1 ;; esac; }
# what a note or a library of modules says, without the code behind it
rowsOf() { LC_ALL=C awk 'NR > 1 { if (/^compiled\t/) exit; print }' "$1"; } # <file>
# the rows of an input that is of modules, else it is C's; adds to $rows or $foreign
takeInput() { # <file>
	if isNote "$1"; then rows+=$(rowsOf "$1")$'\n'
	elif isArchive "$1" && [ "$(uname)" = Darwin ]; then foreign+=("-Wl,-force_load,$1")
	elif isArchive "$1"; then foreign+=(-Wl,--whole-archive "$1" -Wl,--no-whole-archive)
	else foreign+=("$1"); fi
}
# a library by its name: Lean's own are part of every program that needs them, others are found in the folders or by the linker of C
takeLibrary() { # <name> <folder>…
	local folder file
	[[ $LEAN_LIBRARIES != *" $1 "* ]] || return 0
	for folder in "${@:2}"; do
		for file in "$folder/lib$1".{so,dylib}; do
			[ -f "$file" ] || continue
			# a library of modules has only its own; those of others are there before it when it is loaded
			[ -n "$shared" ] && isNote "$file" || takeInput "$file"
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
# all arguments, those too that stand in a file, one a line, in quotes; adds to $arguments
takeArguments() {
	local argument
	for argument in "$@"; do
		if [[ $argument == @* ]]; then
			while IFS= read -r argument; do arguments+=("$argument"); done < <(sed 's/^"\(.*\)"$/\1/;s/\\\(.\)/\1/g' "${argument#@}")
		else arguments+=("$argument"); fi
	done
}
# notes make an archive that is a note; what C is among them goes into one of its own beside it
archive() { # <what to do> [--thin] <archive> <file>…
	local arguments=() argument output objects=() rows= foreign=() wanted=$1
	takeArguments "${@:2}"
	set -- "${arguments[@]}"
	case $wanted in
	rcs | rcsT) ;;
	*) ar "$wanted" "$@"; return ;;
	esac
	# the Mac's makes no thin ones
	[ "$1" != --thin ] || shift
	output=$1; shift
	for argument in "$@"; do if isNote "$argument"; then takeInput "$argument"; else objects+=("$argument"); fi; done
	if [ -z "$rows" ]; then ar rcs "$output" "${objects[@]}"; return; fi
	if [ ${#objects[@]} -gt 0 ]; then
		argument=$(cd "$(dirname "$output")" && pwd)/$(basename "$output").foreign.a
		rm -f "$argument"
		ar rcs "$argument" "${objects[@]}"
		rows+=$(printf 'foreign\t%s\t%s' "$argument" "$(hashOf "$argument")")$'\n'
	fi
	{ echo "$NOTE"; printf %s "$rows"; } >"$output"
}
link() {
	local arguments=() inputs=() output= shared= only= argument folders=() libraries=() rows= foreign=() library=
	takeArguments "$@"
	set -- "${arguments[@]}"
	while [ $# -gt 0 ]; do
		case $1 in
		-o) output=$2; shift ;;
		-c) only=yes ;;
		-shared) shared=yes ;;
		# the program's interpreter is to find all of its functions, not only those that the program calls
		-rdynamic) backendOptions+=(--whole) ;;
		-L) folders+=("$2"); shift ;;
		-L*) folders+=("${1#-L}") ;;
		-l*) libraries+=("${1#-l}") ;;
		-I | -isystem | --sysroot) shift ;;
		# what a program asks for in the words of C's compilers (notes/address-width.md)
		-m64) asked=wide ;;
		-m32) asked=narrow ;;
		-framework) foreign+=("$1" "$2"); shift ;;
		-Wl,-force_load,*) inputs+=("${1##*,}") ;;
		-*) ;;
		*) inputs+=("$1") ;;
		esac
		shift
	done
	[ ${#inputs[@]} -gt 0 ] || { echo "wean: nothing to compile or link" >&2; return 1; }
	if [ -n "$only" ]; then
		# a package that Lean's lake has built before
		! isCOfLean "${inputs[0]}" || { "$home/bin/leanir" --note "$(setupOf "${inputs[0]}")" "${inputs[0]}" "$output"; return; }
		isNote "${inputs[0]}" || { echo "wean: ${inputs[0]} is no module of Lean, and wean compiles no C" >&2; return 1; }
		cp "${inputs[0]}" "$output"
		return
	fi
	for argument in "${inputs[@]}"; do takeInput "$argument"; done
	for argument in "${libraries[@]}"; do takeLibrary "$argument" "${folders[@]}"; done
	if [ -z "$rows" ] && [ -n "$shared" ]; then makeForeign "$output" "${folders[@]/#/-L}"; return; fi
	[ -n "$(fieldOf module 2)" ] || { echo "wean: no module of Lean among ${inputs[*]}, and wean has no part in C" >&2; return 1; }
	while IFS= read -r argument; do [ -z "$argument" ] || takeInput "$argument"; done < <(fieldOf foreign 2)
	if [ ${#foreign[@]} -gt 0 ]; then
		library=$(cd "$(dirname "$output")" && pwd)/$(basename "$output").foreign
		makeForeign "$library" "${folders[@]/#/-L}"
	fi
	if [ -n "$shared" ]; then
		rows=$(ofModules; [ -z "$library" ] || printf 'foreign\t%s\t%s\n' "$library" "$(hashOf "$library")")
		makePlugin "$output"
		tellAgainstWish "$output" "$width"
		return
	fi
	[ -z "$library" ] || backendOptions+=("--foreign=$library")
	rows=$(ofModules; [ -z "$asked" ] || printf 'asked\t%s\n' "$asked"; [ ${#backendOptions[@]} -eq 0 ] || printf 'option\t%s\n' "${backendOptions[@]}")
	makeProgram "$output"
}
# of $rows: those of the modules, and of the folders where their imports are
ofModules() { grep -E '^(module|folder)' <<<"$rows" | awk '!known[$0]++'; }
# the row of the width, for who loads it: that of the wean that links it
WIDTH_ROW=width
ofWidth() { printf '%s\t%s\n' "$WIDTH_ROW" "$width"; }
# the folders of $rows where imports are, but for a library of Lean: this wean has its own, the other may be of one before it
foldersOfImports() {
	local folder
	while IFS= read -r folder; do [ -e "$folder/Init.olean" ] || printf '%s\n' "$folder"; done < <(fieldOf folder 2)
}
# the backend's options for a program or a library of $rows; the modules have to be those that the rows tell of
onModules() { # <program>
	LEAN_PATH=$({ fieldOf module 4; foldersOfImports; } | awk '!known[$0]++' | paste -sd : -)
	{ echo "$NOTE"; ofModules; } >"$1.notes"
	backendOptions+=("--notes=$1.notes")
	onLibrary
}
rootOf() { fieldOf module 2 | head -n 1; }
# what programs load while they run: what is told of its modules, and their code behind it
packPlugin() { # <module> <library> <rows>
	backendOptions+=(--plugin)
	translate "$1" "$2" || return 1
	{ echo "$NOTE"; [ -z "$3" ] || echo "$3"; printf 'compiled\t%s\n' "$answer"; cat "$2.cwasm"; } >"$2.packed"
	mv "$2.packed" "$2"
	rm -f "$2".{notes,wasm,cwasm,missing}
}
# such a library of the modules in $rows
makePlugin() { # <library>
	backendOptions=()
	onModules "$1"
	packPlugin "$(rootOf)" "$1" "$(ofWidth; echo "$rows")"
}
# of $rows: the modules, the first of them its root, and the options that it was asked for with
makeProgram() { # <program>
	local option
	backendOptions=()
	asked=$(fieldOf asked 2)
	while IFS= read -r option; do [ -z "$option" ] || backendOptions+=("$option"); done < <(fieldOf option 2)
	onModules "$1"
	translate "$(rootOf)" "$1" && pack "$1" && rm -f "$1".{notes,wasm,missing} && tellAgainstWish "$1" "$answer"
}
# the host asks for it where a program meets another wean than its own, of the one that it meets. Another start may do the same at once
relink() { # <program>
	local program beside rows make=makeProgram
	program=$(readlink -f "$1")
	if isNote "$program"; then make=makePlugin; rows=$(rowsOf "$program" | grep -v "^$WIDTH_ROW")
	else rows=$(LC_ALL=C awk 'NR > 2 { if (!/^#/) exit; print substr($0, 2) }' "$program"); fi
	[ -n "$rows" ] || { echo "wasm.sh: $program does not say what it was linked of" >&2; return 1; }
	beside=$program.$$
	$make "$beside" && mv "$beside" "$program" || { rm -f "$beside" "$beside".*; return 1; }
}
# A folder laid out as Lean's own; what makes programs lies below lib/wean as in this tree, so that this script serves both.
# Nothing in it knows where it is.
package=$tree/data/lean/package
# Linux and the Mac have two names for the one
processorName() { uname -m | sed s/aarch64/arm64/; }
packageName() { echo "wean-$version-$(uname | sed 's/Darwin/macos/;s/Linux/linux/')-$(processorName)$([ "$width" = "$WEAN_WIDTH" ] || echo "-$width")"; }
# the version of macOS, or of Linux's C library, that a program asks for
neededSystem() { # <program>
	case $(uname) in
	Darwin) otool -l "$1" | awk '/LC_BUILD_VERSION|LC_VERSION_MIN_MACOSX/ { here = 1 } here && /^ *(minos|version) / { needed = $2; here = 0 } END { print needed ? needed : "unknown" }' ;;
	*) LC_ALL=C grep -aoE 'GLIBC_[0-9.]+' "$1" | cut -d_ -f2 | sort -V | tail -n 1 ;;
	esac
}
# refuses programs that ask for a newer system than the one named
runsOnOldest() { # <program>…
	local file needed oldest=$OLDEST_GLIBC
	[ "$(uname)" != Darwin ] || oldest=$OLDEST_MAC
	for file in "$@"; do
		needed=$(neededSystem "$file")
		[ "$(printf '%s\n' "$oldest" "$needed" | sort -V | tail -n 1)" = "$oldest" ] ||
			{ echo "wasm.sh: $file needs version $needed of the system, not only $oldest" >&2; return 1; }
	done
}
# refuses machine code for a newer processor; wasmtime notes at its beginning what parts it asks for
runsOnOldestProcessor() { # <program.cwasm>…
	local file parts part
	for file in "$@"; do
		# each part's name, and behind it whether it is asked for
		parts=$(head -c "$NOTED_BYTES" "$file" | LC_ALL=C grep -aoE $'has_[a-z0-9_]+\x02[\x01]?' | tr '\001\002' '+ ') ||
			{ echo "wasm.sh: $file does not note what it asks of the processor" >&2; return 1; }
		for part in $(sed -n 's/ +$//p' <<<"$parts"); do
			[[ $OLDEST_PARTS == *" $part "* ]] || { echo "wasm.sh: $file asks for $part, which not every processor of $OLDEST_PROCESSOR has" >&2; return 1; }
		done
	done
}
# with the whole times of the files, by which the library's image knows them; the Mac's own rsync cuts them to seconds
carry() { # <folder> <to folder> <what of it, as tar takes it>…
	mkdir -p "$2"
	tar --format=pax -C "$1" -cf - "${@:3}" | tar -xpf - -C "$2"
}
makePackage() {
	local folder own file engine each up
	[ -f "$LIBRARY_DONE" ] || { echo "wasm.sh: the library is not whole (wasm.sh library)" >&2; return 1; }
	folder=$package/$(packageName)
	own=$folder/$OWN
	[ ! -d "$folder" ] || rm -r "$folder"
	mkdir -p "$folder/src/lean"
	# lake's notes on its build name the folders of who built
	carry "$home" "$folder" --exclude='*.trace' --exclude='*.hash' -h bin include share lib/lean "$OWN" library.image "$LIBRARY_INDEX"
	ln -sf wean "$folder/bin/lean"
	(cd "$source" && find . -name '*.lean' ! -type d) | carry "$source" "$folder/src/lean" -T -
	mkdir -p "$own"/{wean,lib}
	cp "$tree/scripts/wasm.sh" "$own/scripts"
	cp "$tree/wean/lean-toolchain" "$own/wean"
	# this script finds them where they are in its tree: wean's modules for both widths, and this folder as wean's
	for each in $(tr ' ' '\n' <<<"$width $PROGRAM_WIDTH" | sort -u); do carry "$(modulesOf "$each")" "$own/$(below "$each")/modules" .; done
	mkdir -p "$own/$(below "$width")"
	up=../../$(below "$width" | sed 's|[^/]*|..|g')
	ln -s "$up" "$own/$(below "$width")/wean"
	engine=$(engineFolder)
	cp "$engine"/lib/libwasmtime.{dylib,so} "$own/lib" 2>/dev/null || true
	chmod u+w "$own"/lib/*
	case $(uname) in
	Darwin)
		install_name_tool -change "$(otool -L "$host" | awk '/libwasmtime/ { print $1 }')" @loader_path/lib/libwasmtime.dylib "$own/host" 2>/dev/null
		codesign -f -s - "$own/host" 2>/dev/null
		;;
	*)
		patchelf --set-rpath '$ORIGIN/lib' "$own/host"
		;;
	esac
	runsOnOldest "$own/host" "$own/lib/libwasmtime.$SHARED" "$folder"/bin/{cadical,leantar} || return 1
	runsOnOldestProcessor "$folder"/bin/*.cwasm "$own/backend.cwasm" || return 1
	cp "$tree"/{LICENSE,LICENSE-APACHE,NOTICE} "$folder"
	mkdir "$folder/licenses"
	cp "$engine/LICENSE" "$folder/licenses/wasmtime"
	cp "$tools/source/cadical/LICENSE" "$folder/licenses/cadical"
	git -C "$tree" rev-parse HEAD >"$own/commit"
	du -sh "$folder"
}
# the public machines that built what others give: their folders are nobody's
PUBLIC_BUILDERS='/(Users|home)/(runner|brew)'
# what no release may hold, with its file; this script itself names it
somethingPrivate() { # <folder>
	find "$1" -type f ! -path '*/lib/wean/scripts/wasm.sh' -print0 |
		LC_ALL=C xargs -0 -n 200 -P "$BUILDERS" grep -HoaE -e '/Users/[A-Za-z0-9._-]+' -e "$(private)" |
		grep -vE ":$PUBLIC_BUILDERS\$" | sort -u || true
}
systemName() {
	case $(uname)-$(uname -m) in
	Darwin-arm64) echo "Macs with Apple chips" ;;
	Darwin-x86_64) echo "Macs with Intel processors" ;;
	*) echo "$(uname) on $(processorName)" ;;
	esac
}
systemNotes() {
	case $(uname) in
	Darwin) echo "It needs macOS $OLDEST_MAC or later. The programs are not signed by Apple: fetched by \`curl\` they run, fetched by a browser macOS may refuse them." ;;
	*) echo "It needs glibc $OLDEST_GLIBC or later (Debian 10, Ubuntu 18.10, RHEL 8) and a processor of $OLDEST_PROCESSOR." ;;
	esac
}
# what a wean of this width can hold
widthNotes() {
	case $width in
	narrow) echo "Its \`lean\` has addresses of 32 bits: faster and smaller than the default one, but with 4 GB at most, too few for \`import Mathlib\` in a plain file. " ;;
	wide) echo "Its \`lean\` has addresses of 64 bits and holds up to 16 GB, enough for \`import Mathlib\` in a plain file. Programs that do not import Lean have 32, unless they are linked with \`-m64\`. " ;;
	esac
}
releaseNotes() { # <release> <archive> [<index>]
	cat <<NOTES
wean's \`lean\`, \`lake\`, \`leanc\` and \`leanchecker\` for $(systemName), with Lean's library as wean built it from its source. It needs no installed Lean.

\`\`\`bash
curl -fL https://github.com/$RELEASES/releases/download/$1/$(basename "$2") | tar -xJf -
$(packageName)/bin/lean --version
\`\`\`

$(widthNotes)$(systemNotes) The programs are native code, compiled through WebAssembly; packages with C code of their own also need the system's C compiler.

SHA-256: \`$(hashOf "$2")\`
NOTES
	[ -z "${3-}" ] || certificateNotes "$1" "$(basename "$3")"
}
certificateNotes() { # <release> <index>
	local from=https://github.com/$RELEASES/releases/download/$1
	cat <<NOTES

## Certificates

\`$2\` names the theorems that wean's kernel and Lean's own have both checked already, those of Lean's library, of eight packages and of Mathlib. A proof of one of these statements need not be run again:

\`\`\`bash
curl -fLO $from/$2 -fLO $from/$2.sig
$(packageName)/bin/lean --certificates=$2 <file.lean>
\`\`\`

\`lean\` takes it only with its signature, made with wean's private key, and says how many proofs came from it; \`#print axioms\` names each. Without the option every proof is checked as usual. What a certificate says and whom it asks you to trust: [benevolent trust](https://github.com/$RELEASES/blob/main/notes/benevolent-trust.md).
NOTES
}
packed() { echo "$package/$(packageName).tar.xz"; }
archivePackage() {
	local name found packed
	name=$(packageName)
	packed=$(packed)
	found=$(somethingPrivate "$package/$name")
	[ -z "$found" ] || { echo "wasm.sh: not packed, something private is in it: $found" >&2; return 1; }
	# a stock Mac unpacks no zstd. The library's image knows a file by its time (wean/Runtime/Image.lean), of which GNU's own format has only the seconds
	tar --format=pax -C "$package" -cf - "$name" | xz -T "$BUILDERS" -3 >"$packed"
	ls -l "$packed"
}
publishPackage() { # [<index>]
	local release packed index=
	if [ $# -gt 0 ]; then
		bash "$tree/scripts/certificates.sh" verify "$1" || return 1
		index=$package/certificates-$version.index
		cp "$1" "$index" && cp "$1.sig" "$index.sig"
	fi
	archivePackage || return 1
	packed=$(packed)
	release=wean-$version-$(date +%Y-%m-%d)-$(hashOf "$packed" | cut -c1-8)
	gh release create "$release" "$packed" ${index:+"$index" "$index.sig"} -R "$RELEASES" --target "$(cat "$package/$(packageName)/lib/wean/commit")" --title "wean for Lean $version" --latest --notes "$(releaseNotes "$release" "$packed" "$index")"
}
# in a folder beside the wean that is there, which stays as it is until the new one is whole
makeWean() {
	local whole=$home before=$home.before sources
	# they may change while it is made
	sources=$(commandSources)
	[ -d "$whole" ] || [ ! -d "$before" ] || mv "$before" "$whole"
	build "$width"
	home=$whole.next
	rm -rf "$home" "$before"
	makeHome "$whole"
	for command in wean lake; do echo "$sources" >"$(madeOf "$command")"; done
	home=$whole
	if [ -d "$whole" ]; then mv "$whole" "$before" && mv "$whole.next" "$whole" && rm -rf "$before"; else mv "$whole.next" "$whole"; fi
}
# what else Lean brings, on the command wean
makeTools() {
	makeLoadedLake
	commandOfLean LakeMain lake
	commandOfLean LeanChecker leanchecker
	ownCommand CompileModule leanir CompileModule.main
	commandOfLean Leanc leanc
}
makeLake() {
	local sources; sources=$(commandSources)
	! isCurrent lake || return 0
	build "$width"
	onLibrary
	rm -f "$(madeOf lake)"
	makeTools
	echo "$sources" >"$(madeOf lake)"
}
[ "${1:-}" != --narrow ] || { useWidth narrow; shift; }
command=${1:-}; [ $# -eq 0 ] || shift
case $command in
link | relink | ar | lean) ;;
*)
	while :; do
		case ${1:-} in
		--narrow) useWidth narrow; shift ;;
		--wide) asked=wide; shift ;;
		--name) givenName=$2; shift 2 ;;
		--counted) counted=yes; backendOptions+=(--counted); shift ;;
		*) break ;;
		esac
	done
	case $command in
	build | make | run | start | kernel) ;;
	*) [ -z "$asked" ] || { echo "wasm.sh: $command takes no --$asked: a wean has $(bitsOf "$WEAN_WIDTH") bits unless it is --narrow, and only a program may ask" >&2; exit 2; } ;;
	esac
	case $command in
	make | kernel) ;;
	*) [ -z "$counted" ] || { echo "wasm.sh: $command takes no --counted" >&2; exit 2; } ;;
	esac
	case $command in
	library | seed) [ "$width" = "$WEAN_WIDTH" ] || { echo "wasm.sh: $command is the same for each width" >&2; exit 2; } ;;
	esac
	;;
esac
case $command in
build) build "$width" "${asked:-$PROGRAM_WIDTH}" ;;
make) [ -n "$counted" ] || ! libraryIsCurrent || onLibrary; make "$1" ;;
start) start "$@" ;;
wean) makeWean ;;
kernel) build "${asked:-$PROGRAM_WIDTH}"; translate wean.Kernel.Main "$made/kernel${asked:+-$asked}${counted:+-counted}" ;;
seed) makeSeed ;;
lake) makeLake ;;
current) isCurrent "$1" ;;
library) makeLibrary "$@" ;;
package) makePackage ;;
archive) archivePackage ;;
notes) releaseNotes "$1" "$(packed)" ;;
publish) publishPackage "$@" ;;
link) link "$@" ;;
relink) relink "$1" ;;
ar) archive "$@" ;;
lean) unset LEAN_PATH LEAN_SYSROOT; exec "$home/bin/wean" "$@" ;;
run) build "$width" "${asked:-$PROGRAM_WIDTH}"; ! libraryIsCurrent || onLibrary; make "$1"; start "$@" ;;
*) sed -n '2,28p' "$0" >&2; exit 2 ;;
esac
