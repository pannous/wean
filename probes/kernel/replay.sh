#!/usr/bin/env bash
# probes/kernel/replay.sh <n> <Module>...: wean's kernel behind the calls of Lean's elaborator against Lean's own; see replay.lean
set -euo pipefail
cd "$(dirname "$0")/../.."
bin=~/.elan/toolchains/leanprover--lean4---v4.34.1/bin made=data/lean/programs
parts=$(cd wean && ls Kernel/*.lean | grep -vE 'Main|Json|Export' | sed 's/\.lean$//')
# shellcheck disable=SC2046
"$bin/lake" --dir=wean build $(for part in $parts; do echo "${part/\//.}:o"; done) | grep -v '^[✔ℹ]' || true
objects=$(for part in $parts; do ls data/lean/ir/"$part".c.o*; done | grep -vE '(hash|trace)$')
LEAN_PATH=$PWD/data/lean/lib/lean "$bin/lean" -c $made/replay.c probes/kernel/replay.lean
# shellcheck disable=SC2086
"$bin/leanc" -O2 -o $made/replay.exe $made/replay.c $objects
rate=$1; shift
# at most four at a time
printf '%s\n' "$@" | xargs -P 4 -I{} sh -c "$made/replay.exe $rate {} >$made/replay.{}.out 2>&1"
for module in "$@"; do grep -hE "ms\$|DIFF|ONLY|other words\$|^uncaught|both accept|casesOn [a-zD]+" "$made/replay.$module.out" | grep -vE "[a-z] [^ ]+: other words"; done
