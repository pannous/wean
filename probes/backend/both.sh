#!/usr/bin/env bash
# probes/backend/both.sh <file.lean>: runs a program natively and as WebAssembly; the first lines that differ, and how many.
set -uo pipefail
cd "$(dirname "$0")/../.."
name=$(basename "$1" .lean) made=data/lean/programs
~/.elan/toolchains/leanprover--lean4---v4.34.1/bin/lean --run "$1" >"$made/$name.native" 2>&1 &
bash scripts/wasm.sh make "$1" && bash scripts/wasm.sh start "$1" >"$made/$name.wasm.out" 2>&1
wait
wc -l "$made/$name.native" "$made/$name.wasm.out" | head -2
diff "$made/$name.native" "$made/$name.wasm.out" | grep -c '^<'
diff "$made/$name.native" "$made/$name.wasm.out" | cut -c1-300 | head -"${2:-12}"
