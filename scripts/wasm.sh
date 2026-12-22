#!/usr/bin/env bash
# scripts/wasm.sh: a Lean program as WebAssembly, by wean's backend.
#   wasm.sh <file.lean> [<argument>…]   makes data/lean/programs/<name>.wasm and runs it
set -euo pipefail
cd "$(dirname "$0")/.."
bin=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' wean/lean-toolchain)/bin
file=$1; shift
name=$(basename "$file" .lean) made=$PWD/data/lean/programs
mkdir -p "$made"
"$bin/lake" --dir=wean build backend >"$made/build.log" 2>&1 || { cat "$made/build.log" >&2; exit 1; }
bash scripts/runtime.sh
export LEAN_PATH=$PWD/data/lean/runtime:$made
"$bin/lean" -R "$(dirname "$file")" -o "$made/$name.olean" "$file"
data/lean/bin/backend "$name" "$made/$name.wasm" 2>"$made/$name.missing"
wasmtime run "$made/$name.wasm" "$@"
