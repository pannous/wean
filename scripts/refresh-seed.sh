#!/bin/bash
# Refresh wap's seed: wap-seed/wap.wasm beside the native wap, the compiler wap's tests and census start from
# (test/wap/compile.sh), with the types module and kernel it reads beside it. Stage A is the seed compiling
# wap/compiler.wap beside the seed's own types module, so a rule form the tree's types module is the first to write is
# known; B is A compiling it beside the tree's types module, C is B compiling it again. The last stage built is the new
# seed once it compiles and runs hello: no identical bytes asked, a fixpoint is only reported. A
# compiler source word new in the tree's types module reaches the source a seed later: such a change lands after a
# refresh. The native wap is rebuilt from the tree's driver by the new seed. The seed is this tree's own, in data/seed
# (scripts/lib/platform.sh WEAN_SEED): nothing outside the tree is written. The one it replaces
# is kept in data/seeds/<its name>, and wap-seed.lock names the new one, committed in the tree.
# usage: scripts/refresh-seed.sh [--check]          (--check: run the stages, replace nothing)
#        scripts/refresh-seed.sh --adopt <folder>   the seed copied from a native wap's folder (~/dev/bin), where
#                                                   wap-seed.lock names that very compiler
#        scripts/refresh-seed.sh --publish          the seed as a GitHub release, named as in wap-seed.lock
#        scripts/refresh-seed.sh --fetch            that release as the seed of a tree that has none; on a system it holds
#                                                   no archive for, the modules of another, which are the same on all,
#                                                   beside a native wap built here (native_built)
# The modules run on the native wap on PATH (scripts/lib/wap-host.sh). A stage takes about half a minute.
set -u -o pipefail
STAGES="A B C"
LOCK=wap-seed.lock
# what the new seeds are named by, before their date and hash
SEED_NAME=wean-seed
RELEASE_REPOSITORY=pannous/wean
# what a run writes into the seed's folder and makes again: compiled machine code and its locks
SEED_CACHES=('*.cwasm' '.tools.lock.*')
# what no published file may hold, beside the mail address git commits with
SECRETS='gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|sk-(ant|proj)-[A-Za-z0-9_-]{16,}|(^|[^A-Za-z0-9])sk-[A-Za-z0-9_-]{32,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY'
# how much more the new compiler may cost than the seed compiling wap's source, in percent, before the new seed is
# refused as slower; each is timed this many times in turns and counted by its best, so a busy machine, which slows a
# run by up to twice as much an hour later, slows both alike
SLOWER_PERCENT=200
TIMING_ROUNDS=2
source "$(dirname "$0")/lib/wap-beside.sh"
tree=$WEAN_TREE
hash_of() { shasum -a 256 "$1" | cut -d' ' -f1; }
stop() { echo "refresh-seed: $*" >&2; exit 1; }
seed_name() { cut -d' ' -f1 "$tree/$LOCK"; }
# the archive's name on this machine, as it holds a native program
own_system() { echo "$(uname -s)-$(uname -m)"; }
seed_archive() { echo "$(seed_name)-$(own_system).tar.gz"; }
# the system whose archive every release holds
PUBLISHED_SYSTEM=Darwin-arm64
# archive_fetched <file> <url>: whether it came (macOS's curl with --retry ends with 0 on a 404 too)
archive_fetched() { curl -fsSL --retry 3 -o "$1" "$2" && [ -s "$1" ]; }
archive_url() { echo "https://github.com/$RELEASE_REPOSITORY/releases/download/$(seed_name)/$(seed_name)-$1.tar.gz"; }
# native_built <seed folder>: the native wap in it made this system's: the tree's driver compiled by the folder's own
# compiler, which the wap on PATH runs, and linked with the runtime library in the lib/ beside that wap
native_built() {
	local host library=lib/libwarp_wasmtime
	host=$(command -v wap) || stop "no wap on PATH to build this system's from"
	host=$(dirname "$(readlink -f "$host")")
	rm -rf "$1/wap" "$1/lib" && mkdir "$1/lib" && cp -L "$host/$library".* "$1/lib/" || stop "no $library beside the wap in $host"
	wap_linked "$1"
	"$tree/wap/extensions/native/build.sh" --fast "$1/wap-seed/wap.wasm" "$tree/wap/extensions/native/driver.wap" "$1/wap" "${WAP_LINKED[@]}" || stop "this system's native wap was not built"
	echo 'print "Hello"' >"$1/hello.wap"
	[[ $("$1/wap" "$1/hello.wap" 2>&1) == *Hello* ]] || stop "the native wap built here says no hello: $("$1/wap" "$1/hello.wap" 2>&1 | tail -1)"
	rm "$1/hello.wap"
}
seed_absent() { [ ! -e "$WEAN_SEED" ] || stop "$WEAN_SEED is there already"; }
is_locked_seed() { [ "$(hash_of "$1/wap-seed/wap.wasm")" = "$(cut -d' ' -f2 "$tree/$LOCK")" ]; }
case ${1-} in
	--adopt)
		from=$(cd "${2:?usage: refresh-seed.sh --adopt <folder of a native wap>}" && pwd) || exit 2
		seed_absent
		is_locked_seed "$from" || stop "$from holds another compiler than $LOCK names"
		adopting=$WEAN_SEED.$$
		mkdir -p "$adopting/lib" && cp -c "$from/wap" "$adopting/" && cp -cR "$from/wap-seed" "$adopting/" && cp -c "$from/lib/libwarp_wasmtime.dylib" "$adopting/lib/" &&
			mv "$adopting" "$WEAN_SEED" && echo "refresh-seed: $WEAN_SEED copied from $from"
		exit ;;
	--publish)
		seed_required
		is_locked_seed "$WEAN_SEED" || stop "$WEAN_SEED holds another compiler than $LOCK names"
		git -C "$tree" diff --quiet origin/main -- "$LOCK" || stop "origin's main names another seed than $LOCK here: push first"
		publishing=$(mktemp -d "$tree/data/publish-seed.XXXXXX") || exit 2
		trap 'rm -rf "$publishing"' EXIT
		archive=$publishing/$(seed_archive)
		COPYFILE_DISABLE=1 tar -C "$WEAN_SEED" "${SEED_CACHES[@]/#/--exclude=}" --no-xattrs --uid 0 --gid 0 --uname '' --gname '' -czf "$archive" . &&
			mkdir "$publishing/unpacked" && tar -C "$publishing/unpacked" -xzf "$archive" || stop "no archive was made"
		mail=$(git -C "$tree" config user.email) || stop "git knows no mail address to search the archive for"
		leaks=$(grep -rlaF -e "$mail" "$publishing/unpacked"; grep -rlaE -e "$SECRETS" "$publishing/unpacked")
		[ -z "$leaks" ] || stop "not published, a mail address or a secret is in: $leaks"
		gh release create "$(seed_name)" "$archive" -R "$RELEASE_REPOSITORY" --target "$(git -C "$tree" rev-parse origin/main)" --title "$(seed_name)" \
			--notes "The compiler wean is built with, as $LOCK names it. \`scripts/refresh-seed.sh --fetch\` puts it into a clone."
		exit ;;
	--fetch)
		seed_absent
		mkdir -p "$tree/data" && fetching=$(mktemp -d "$tree/data/fetch-seed.XXXXXX") || exit 2
		trap 'rm -rf "$fetching"' EXIT
		system=$(own_system)
		url=$(archive_url "$system")
		archive_fetched "$fetching/archive" "$url" || {
			echo "refresh-seed: no archive for $system: the modules come from $PUBLISHED_SYSTEM's, the native wap is built here" >&2
			system=$PUBLISHED_SYSTEM
			url=$(archive_url "$system")
			archive_fetched "$fetching/archive" "$url" || stop "nothing fetched from $url"
		}
		mkdir "$fetching/seed" && tar -C "$fetching/seed" -xzf "$fetching/archive" || stop "$url does not unpack"
		is_locked_seed "$fetching/seed" || stop "$url holds another compiler than $LOCK names"
		[ "$system" = "$(own_system)" ] || native_built "$fetching/seed"
		mv "$fetching/seed" "$WEAN_SEED" && echo "refresh-seed: $WEAN_SEED fetched, $(seed_name)"
		exit ;;
esac
check=
[ "${1-}" = --check ] && { check=1; shift; }
seed_required
seed=$(wap_seed_found)
# the scratch folder by its real path: a module's WASI follows no link, and data/ is often one (test/wap/compile.sh)
mkdir -p "$tree/data" && scratch=$(cd -P "$(mktemp -d "$tree/data/refresh-seed.XXXXXX")" && pwd -P) || exit 2
trap 'rm -rf "$scratch"' EXIT
# every stage runs in the scratch folder on its own copy of the tree, the compiler's source included, as the tests build
# it (test/wap/compile.sh folder_built), on paths relative to it: the warm state written there names the files its
# compiler reads, each by one spelling
wap_beside_copied "$tree" "$scratch" && (cd "$tree/wap" && cp -R "${WAP_SOURCE[@]}" "$scratch/") && cd "$scratch" || exit 2
# the seed runs from the scratch folder, reading the tree's library there (scripts/lib/wap-beside.sh wap_seed_linked)
seed_run=$(wap_seed_linked "$seed" "$scratch") || exit 2

echo 'print "Hello"' >"$scratch/hello.wap"
# prepared <compiler>: what the compiler built from the tree holds, written beside the tree's source first
# (scripts/lib/wap-beside.sh wap_stage_prepared)
prepared() { wap_stage_prepared "$1" "$seed_run" . >"$scratch/stage.log" 2>&1 || { echo "refresh-seed: $(basename "$1" .wasm) wrote no library or warm state: $(tail -3 "$scratch/stage.log")" >&2; exit 1; }; }
# timed <compiler> <output> <seed>: the prepared compiler compiling wap's source, as a program where it is the seed,
# else as sources (none: every compiler reads it as sources); its cost in user + system CPU seconds in
# $cost, timed warm: a first hello lets the host compile a new module's machine code before the clock starts, else a
# new compiler pays for it
timed() {
	wap_ran "$1" "$scratch/hello.wap" "$scratch/warm.wasm" >/dev/null 2>&1
	cost=$( { TIMEFORMAT="%U %S"; time wap_stage_compiled "$1" "$3" . "$2" >"$scratch/stage.log" 2>&1; } 2>&1 | awk '{ printf "%.1f", $1 + $2 }')
	[ -f "$2" ] || { echo "refresh-seed: $(basename "$2" .wasm) FAILED: $(tail -3 "$scratch/stage.log")" >&2; exit 1; }
}
# stage <compiler> <output>: the compiler compiling wap's source, prepared and timed
stage() {
	local start=$SECONDS
	prepared "$1"
	timed "$1" "$2" "$seed_run"
	echo "refresh-seed: $(basename "$2" .wasm) $(wc -c <"$2" | tr -d ' ') B in $((SECONDS - start)) s, $cost s CPU, sha256 $(shasum -a 256 "$2" | cut -c1-16)"
}
# the lesser of two costs, the first when the second is empty
least() { awk -v a="$1" -v b="${2:-$1}" 'BEGIN { printf "%.1f", (a < b ? a : b) }'; }
runner=$seed_run
previous=$seed_run
for name in $STAGES; do
	stage "$previous" "$name.wasm"
	if [ "$previous" != "$seed_run" ] && cmp -s "$previous" "$name.wasm"; then echo "refresh-seed: $name is the same bytes as the stage before: a fixpoint"; fi
	runner=$previous
	previous=$name.wasm
done
chosen=$previous

# the seed and the compiler that built the last stage, timed in turns, each by its best round, both alike: the seed holds
# no library or warm state (it cannot write the tree's, whose forms only the new compiler knows), so neither compiler is
# given one, each reads wap's types module beside it, and only the compile is timed
round_timed() { prepared "$seed_run" && timed "$1" "$scratch/timed.wasm" "$1"; }
old_cost=
new_cost=
for round in $(seq "$TIMING_ROUNDS"); do
	round_timed "$seed_run"
	old_cost=$(least "$cost" "$old_cost")
	round_timed "$runner"
	new_cost=$(least "$cost" "$new_cost")
	echo "refresh-seed: timing round $round: the seed $old_cost s CPU at best, the new compiler $new_cost s"
done

hello=$(wap_ran "$chosen" "$scratch/hello.wap" "$scratch/hello.wasm" 2>&1 && wap_ran "$scratch/hello.wasm" 2>&1)
echo "$hello" | grep -q Hello || { echo "refresh-seed: $(basename "$chosen" .wasm) runs no hello ($(echo "$hello" | tail -1 | cut -c1-200)); the seed stays" >&2; exit 1; }
echo "refresh-seed: wap's source took $new_cost s CPU with the new compiler, $old_cost s with the seed it replaces"
awk -v new="$new_cost" -v old="$old_cost" -v most="$SLOWER_PERCENT" 'BEGIN { exit !(new * 100 <= old * most) }' || { echo "refresh-seed: the new compiler is over ${SLOWER_PERCENT}% of the seed's time; the seed stays" >&2; exit 1; }
# the build stamp appended to a compiler, the custom section wap.build of lines: the tree's commit, when it was built
# (`wap version` shows it, wap/extensions/native/commands.wap; as warp's stamp, core/native/warp.warp stamped)
stamped() {
	python3 - "$1" "$2" "$(date '+%Y-%m-%d %H:%M')" <<'PY'
import sys
path, commit, built = sys.argv[1:]
name = b"wap.build"
payload = bytes([len(name)]) + name + f"{commit}\n{built}".encode()
size, leb = len(payload), bytearray()
while True:
    byte, size = size & 127, size >> 7
    leb.append(byte | (128 if size else 0))
    if not size:
        break
open(path, "ab").write(b"\0" + bytes(leb) + payload)
PY
}
source_commit=$(git -C "$tree" rev-parse HEAD)
# the seed, what it reads beside it and the native wap built by it (wap/extensions/native/driver.wap), staged in the
# scratch folder as installed: <staged>/wap beside <staged>/wap-seed and the runtime library in <staged>/lib
folder=$(dirname "$seed")
native=$(dirname "$folder")
staged=$scratch/staged
# the tools are built from the tree and embed its library module and warm state (wap/prove/laws.wap), so the new seed
# writes both first
prepared "$chosen" || exit 1
for held in "$WAP_LIBRARY_MODULE" "$WAP_WARM"; do cp "$scratch/${held##*/}" "$tree/$held.$$" && mv -f "$tree/$held.$$" "$tree/$held" || exit 1; done
mkdir -p "$staged/lib" && cp -p "$native/lib/libwarp_wasmtime".* "$staged/lib/" && mkdir "$staged/wap-seed" &&
	cp "$chosen" "$staged/wap-seed/wap.wasm" && stamped "$staged/wap-seed/wap.wasm" "$source_commit" &&
	wap_beside_mirrored "$tree" "$staged/wap-seed" && wap_tools_built "$tree" "$staged/wap-seed/wap.wasm" || { echo "refresh-seed: the seed was not staged; the seed stays" >&2; exit 1; }
wap_linked "$native"
"$tree/wap/extensions/native/build.sh" --fast "$staged/wap-seed/wap.wasm" "$tree/wap/extensions/native/driver.wap" "$staged/wap" "${WAP_LINKED[@]}" || { echo "refresh-seed: the native wap was not built; the seed stays" >&2; exit 1; }
# the staged wap checked as it will be used (scripts/lib/wap-beside.sh wap_staged_checked); the seed's folder keeps the
# library's source, as a native program's build reads types/host.wap, which no warm state holds yet
failed=$(wap_staged_checked "$staged/wap" "$tree" "$scratch") || { echo "refresh-seed: the staged wap $failed; the seed stays" >&2; exit 1; }
# every library module compiled alone with it and the proof vocabulary verified by the staged wap, as with the seed it
# becomes (scripts/lib/wap-beside.sh): each red named, the seed refused only for a red of a module the proofs read
# that test/reds.txt does not know
library=$(wap_library_compiled "$chosen"; wap_library_verified "$staged/wap" "$tree") || { printf '%s\n' "$library" >&2; echo "refresh-seed: library verification failed to complete; the seed stays" >&2; exit 1; }
grep '^✗' <<<"$library" >&2
refused=$(wap_library_refused "$tree" <<<"$library") || { echo "refresh-seed: the proofs read library modules red beyond test/reds.txt:$refused the seed stays" >&2; exit 1; }
if [ -n "$check" ]; then
	cmp -s "$chosen" "$seed" && echo "refresh-seed: the seed is that stage" || echo "refresh-seed: the seed differs from that stage (--check: kept)"
	exit 0
fi
# the seed replaced is kept, by its name, so every link of the seed chain stays; the new one moves into its place
kept=$tree/data/seeds/$(seed_name)
mkdir -p "$(dirname "$kept")" && mv "$WEAN_SEED" "$kept" && mv "$staged" "$WEAN_SEED" || { echo "refresh-seed: the install broke off; the old seed is $kept" >&2; exit 1; }
sha=$(hash_of "$seed")
name=$SEED_NAME-$(date +%Y-%m-%d)-${sha:0:8}
echo "$name $sha" >"$tree/$LOCK"
git -C "$tree" commit -q -m "chore: $LOCK names $name, built from ${source_commit:0:10}" -- "$LOCK" && echo "refresh-seed: $name is the seed, $LOCK committed"
