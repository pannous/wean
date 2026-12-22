#!/bin/bash
# profile-verify.sh <program.wap> <out folder> [--cold|--warm [<function>…]]: where the instructions of wap verify go, by function
# (wasmtime's perf map + /usr/bin/sample, as notes/OLD/speed.md). The tree's verify tool and its types module are merged
# into one module (the tool imports the types module by its file name, which wasmtime cannot satisfy), run under
# the wasmtime CLI with the certificates of a first run (writing them into the folder) and sampled on the second;
# --cold samples the first, the run that searches. Leaves merged.wasm, sample.txt, perf.map and self.txt (top of
# stack by function, wasm frames only: idle runtime threads are most of the samples) in the out folder.
set -o pipefail
HEAP=2147483648
SAMPLE_SECONDS=120
FEATURES=(--mvp-features --enable-gc --enable-reference-types --enable-exception-handling --enable-tail-call --enable-bulk-memory
	--enable-multivalue --enable-sign-ext --enable-nontrapping-float-to-int --enable-mutable-globals --rename-export-conflicts)
WASMTIME_FEATURES=gc=y,function-references=y,exceptions=y,tail-call=y
tree=$(cd -P "$(dirname "$0")/.." && pwd -P)
usage() { awk 'NR > 1 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; }
[[ ${1-} == --help || ${1-} == -h ]] && { usage; exit 0; }
[[ $# -ge 2 ]] || { usage >&2; exit 2; }
program=$(cd -P "$(dirname "$1")" && pwd -P)/$(basename "$1")
out=$(mkdir -p "$2" && cd -P "$2" && pwd -P)
sampled=warm; [[ ${3-} == --cold ]] && sampled=cold
# the functions named after it get their inclusive share of the samples printed too (scripts/profile_self.py)
source "$tree/test/wap/compile.sh" >/dev/null
wap=$(tools_built) || exit 1
seed=$(dirname "$wap")/wap-seed
# the types module the tool imports by name: beside it, else one store folder up
types=$(wasm-tools print "$seed/verify.wasm" | grep -o '(import "types-[0-9]*\.wasm"' | head -1 | cut -d'"' -f2)
types_file=$seed/$types; [[ -f $types_file ]] || types_file=$(dirname "$(dirname "$seed")")/$types
# the tool's main is the second one the merge names, the types module's own being first
wasm-merge "$types_file" "$types" "$seed/verify.wasm" verify -g "${FEATURES[@]}" -o "$out/merged.wasm" || exit 1
tool_main=$(wasm-tools print "$out/merged.wasm" | grep -o '(export "main_[0-9]*"' | head -1 | cut -d'"' -f2)
run=(wasmtime run -W "$WASMTIME_FEATURES" -C collector=copying -O gc-heap-initial-size=$HEAP --profile perfmap
	--dir=".::$seed" --dir=/ --argv0 "$seed/verify.wasm" --invoke "$tool_main" "$out/merged.wasm"
	--seed "$seed" --certificates --signed "$seed/types/types.certs" --certify "$out/own.certs")
rm -f "$out/own.certs"; cd "$seed" || exit 1
[[ $sampled == warm ]] && { "${run[@]}" --again "$program" >"$out/first.txt" 2>&1; head -3 "$out/first.txt"; }
# wasmtime itself in the background, so the sampled process and the perf map's are the verify's
"${run[@]}" "$program" >"$out/run.txt" 2>&1 &
pid=$!
sleep 0.2
/usr/bin/sample "$pid" $SAMPLE_SECONDS 1 -mayDie -file "$out/sample.txt" >/dev/null 2>&1
wait "$pid"
head -3 "$out/run.txt"
cp "/tmp/perf-$pid.map" "$out/perf.map.new" && mv -f "$out/perf.map.new" "$out/perf.map"
python3 -I "$tree/scripts/profile_self.py" "$out/sample.txt" "$out/perf.map" "${@:4}" >"$out/self.txt"
echo "$out/self.txt: $(wc -l <"$out/self.txt") functions"
