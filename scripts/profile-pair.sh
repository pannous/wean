#!/bin/bash
# profile-pair.sh <before sha> <after sha> [<function>…]: where the self compile's instructions went between two commits,
# by function. Each commit's tree is extracted (git archive) into data/profile/p-<sha>, its wap1 built as that tree
# builds it (test/wap/compile.sh) from the seed its wap-seed.lock names, and wap1 compiling the tree's own compiler is
# run under the wasmtime CLI with a perf map and sampled by /usr/bin/sample (Homebrew's `sample` shadows it), in a job
# slot. Leaves sample.txt, perf.map and self.txt per commit in data/profile/prof-<sha>, and the self time deltas
# (scripts/profile_self.py --compare, as shares); a commit sampled before is not sampled again in data/profile/pair-<before>-<after>.txt. Functions named after the shas get
# their inclusive share printed per run.
set -o pipefail
HEAP=3221225472
# the sampler stops when the compile ends (-mayDie); this only caps a runaway
SAMPLE_SECONDS=3600
SAMPLE_INTERVAL_MS=1
WASMTIME_FEATURES=gc=y,function-references=y,exceptions=y,tail-call=y
REPOSITORY=pannous/wap
repo=$(cd -P "$(dirname "$0")/.." && pwd -P)
# by its real path: a module's WASI follows no link, and data/ is often one
profiles=$(mkdir -p "$repo/data/profile" && cd -P "$repo/data/profile" && pwd -P) || exit 2
usage() { awk 'NR > 1 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; }

# sampled <wap1 folder> <source> <out> [<function>…]: wap1 compiling <source> under wasmtime, sampled (run in a job slot)
sampled() {
	local folder=$1 source=$2 out=$3 pid
	shift 3
	# the compiler finds its types module and kernel beside argv[0]; the folder's own preopen comes first, as the guest
	# reads a path through the first preopen holding it
	local run=(wasmtime run -W "$WASMTIME_FEATURES" -C collector=copying -O gc-heap-initial-size=$HEAP --profile perfmap
		--dir=".::$folder" --dir=/ --argv0 "$folder/wap1.wasm" --invoke main "$folder/wap1.wasm")
	cd "$folder" || return 1
	echo 'print "hello"' >"$out/hello.wap"
	"${run[@]}" "$out/hello.wap" "$out/hello.wasm" >"$out/run.txt" 2>&1 || { echo "wap1 under wasmtime fails on hello:"; cat "$out/run.txt"; return 1; }
	# wasmtime itself in the background (not a shell function), so the sampled process and the perf map's are the compile's
	"${run[@]}" "$source" "$out/profiled.wasm" >"$out/run.txt" 2>&1 &
	pid=$!
	/usr/bin/sample "$pid" $SAMPLE_SECONDS $SAMPLE_INTERVAL_MS -mayDie -file "$out/sample.txt" >/dev/null 2>&1
	wait "$pid"
	echo "exit $?" >>"$out/run.txt"
	cp "/tmp/perf-$pid.map" "$out/perf.map.new" && mv -f "$out/perf.map.new" "$out/perf.map" && rm -f "/tmp/perf-$pid.map"
	python3 -I "$repo/scripts/profile_self.py" "$out/sample.txt" "$out/perf.map" "$@" >"$out/self.txt"
	echo "$out: $(tail -1 "$out/run.txt"), $(grep '^total' "$out/self.txt")"
}

# seed_path <tree>: the folder of a native wap whose wap-seed/ is the seed the tree's wap-seed.lock names, to lead PATH:
# the installed one when it is that seed, else the installed native wap and its library (wasmtime's, which a tree's
# native wap build links) beside that release, fetched into seed-<sha8>
seed_path() {
	local release hash installed folder
	read -r release hash <"$1/wap-seed.lock" || return 1
	installed=$(dirname "$(readlink -f "$(command -v wap)")")
	[ "$(shasum -a 256 "$installed/wap-seed/wap.wasm" | cut -d' ' -f1)" != "$hash" ] || { echo "$installed"; return; }
	folder=$profiles/seed-${hash:0:8}
	if [ ! -f "$folder/wap-seed/wap.wasm" ]; then
		mkdir -p "$folder/wap-seed" && gh release download "$release" -R "$REPOSITORY" -D "$folder/release" --clobber 2>/dev/null &&
			tar -xzf "$folder/release/wap-seed-beside.tar.gz" -C "$folder/wap-seed" && cp "$folder/release/wap.wasm" "$folder/wap-seed/" &&
			cp "$installed/wap" "$folder/wap" && ln -s "$installed/lib" "$folder/lib" || { echo "seed $release not fetched" >&2; return 1; }
	fi
	echo "$folder"
}

# profiled <sha> [<function>…]: the commit's tree extracted, its wap1 built, and sampled into prof-<sha>
profiled() {
	local sha=$1 tree=$profiles/p-$1 out=$profiles/prof-$1 wap1
	shift
	# a commit sampled before keeps its sample: the same tree samples the same compile
	[ -s "$out/sample.txt" ] && [ -s "$out/perf.map" ] && { echo "$out: sampled before"; return; }
	[ -d "$tree/wap" ] || { mkdir -p "$tree" && git -C "$repo" archive "$sha" | tar -x -C "$tree"; } || return 1
	mkdir -p "$out" || return 1
	# in a subshell: compile.sh's build folder lives as long as the shell that sourced it
	(
		PATH="$(seed_path "$tree"):$PATH" || exit 1
		source "$tree/test/wap/compile.sh" || exit 1
		wap1=$(compiler_built "$stage/self" 1) || { echo "$sha: wap1 not built: $wap1"; exit 1; }
		"$repo/scripts/job-slot.sh" bash "$0" --sampled "$(dirname "$wap1")" "$source_compiler" "$out" "$@"
	)
}

[[ ${1-} == --help || ${1-} == -h ]] && { usage; exit 0; }
[[ ${1-} == --sampled ]] && { shift; sampled "$@"; exit; }
[[ $# -ge 2 ]] || { usage >&2; exit 2; }
before=$(git -C "$repo" rev-parse --short "$1") && after=$(git -C "$repo" rev-parse --short "$2") || exit 2
shift 2
for sha in "$before" "$after"; do
	profiled "$sha" "$@" || exit 1
done
python3 -I "$repo/scripts/profile_self.py" --compare "$profiles/prof-$before" "$profiles/prof-$after" >"$profiles/pair-$before-$after.txt"
echo "$profiles/pair-$before-$after.txt"
