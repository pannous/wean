#!/usr/bin/env bash
tree=$(cd "$(dirname "$0")/../.." && pwd -P)
library="$tree/wap/proofs/soundness.lean"
theorems=(implication_chain acceptance_sound soundness_excludes_false stage_preservation certificate_reuse)
source "$tree/test/native/checks.sh"

mkdir -p "$tree/data/soundness" || exit 1
scratch=$(mktemp -d "$tree/data/soundness/check.XXXXXX") || exit 1
trap 'rm -rf "$scratch"' EXIT
probe="$scratch/soundness.lean"
cat "$library" >"$probe" || exit 1
printf '#print axioms Wap.Soundness.%s\n' "${theorems[@]}" >>"$probe"
report=$(lean "$probe" 2>&1) || { printf '%s\n' "✗ soundness schemas check in Lean: $report"; exit 1; }
expected=$(printf "'Wap.Soundness.%s' does not depend on any axioms\n" "${theorems[@]}")
check 'conditional soundness schemas check without logical axioms' "$report" "$expected"
exit "$failures"
