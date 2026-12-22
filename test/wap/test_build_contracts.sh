#!/usr/bin/env bash
tree=$(cd "$(dirname "$0")/../.." && pwd -P)
source "$tree/scripts/lib/platform.sh"
source "$tree/test/native/checks.sh"
mkdir -p "$tree/data/build-contracts" || exit 1
scratch=$(mktemp -d "$tree/data/build-contracts/check.XXXXXX") || exit 1
trap 'rm -rf "$scratch"' EXIT

publication() {
	local name=$1 destination=$2 expected=$3 status=0
	mkdir -p "$scratch/$name"
	printf '%s\n' staged >"$scratch/$name/ready"
	placed "$scratch/$name" "$scratch/$destination" ready >"$scratch/$name.log" 2>&1 || status=$?
	check "$name publication status" "$status" "$expected"
	[ "$status" = "$expected" ]
}

publication successful published 0
check 'published build contains its output' "$(cat "$scratch/published/ready")" staged
publication duplicate published 0
check 'competing build stays complete' "$(cat "$scratch/published/ready")" staged
publication missing-parent missing/published 1
check 'failed publication retains its output' "$(cat "$scratch/missing-parent/ready" 2>/dev/null)" staged
mkdir "$scratch/incomplete"
printf '%s\n' unrelated >"$scratch/incomplete/other"
publication invalid-winner incomplete 1
check 'invalid winner retains the staged output' "$(cat "$scratch/invalid-winner/ready" 2>/dev/null)" staged
mkdir "$scratch/unfinished"
status=0
placed "$scratch/unfinished" "$scratch/unfinished-output" ready >"$scratch/unfinished.log" 2>&1 || status=$?
check 'unfinished build cannot be published' "$status" 1
check 'unfinished build is retained' "$(test -d "$scratch/unfinished" && echo yes)" yes
publication concurrent-one concurrent 0 &
first=$!
publication concurrent-two concurrent 0 &
second=$!
status=0
wait "$first" || status=$?
wait "$second" || status=$?
check 'concurrent publishers succeed' "$status" 0
check 'concurrent publication contains its output' "$(cat "$scratch/concurrent/ready")" staged

source "$tree/scripts/lib/wap-beside.sh"
mkdir "$scratch/lib"
printf '%s\n' 'axiom choice: Prop' >"$scratch/lib/classical.wap"
verification() {
	local verifier=$1 expected=$2 status=0
	output=$(wap_library_verified "$verifier" "$scratch" 2>"$scratch/verifier.log") || status=$?
	check 'library verification completion status' "$status" "$expected"
}
verification "$scratch/absent-verifier" 1
check 'unavailable verifier reports no successes' "$(printf '%s\n' "$output" | grep -c '^✓')" 0
check 'unavailable verifier preserves its exit status' "$(printf '%s\n' "$output" | grep -c 'verifier exited 127:')" 1
check 'unavailable verifier preserves its diagnostic' "$(grep -c 'absent-verifier' "$scratch/verifier.log")" 1
verification "$(command -v wap)" 0
check 'real verifier accepts an axiom' "$output" '✓ lib/classical.wap verifies'
printf '%s\n' 'theorem five: 2 + 2 == 5 := refl' >"$scratch/lib/classical.wap"
verification "$(command -v wap)" 0
check 'located proof refusal remains a reported check' "$(printf '%s\n' "$output" | grep -c '^✗ lib/classical.wap verifies:')" 1
printf '%s\n' 'law wrong: 2 + 2 == 5' >"$scratch/lib/classical.wap"
verification "$(command -v wap)" 1
check 'failed law prevents successful verification' "$(printf '%s\n' "$output" | grep -c '^✗ lib/classical.wap verifies:')" 1

mkdir "$scratch/native-staged" "$scratch/native-cached"
for folder in native-staged native-cached; do printf '#!/bin/sh\nexit 0\n' >"$scratch/$folder/wap"; done
chmod +x "$scratch/native-staged/wap"
status=0
placed "$scratch/native-staged" "$scratch/native-cached" wap -x >"$scratch/native.log" 2>&1 || status=$?
check 'nonexecutable cached native is not a winner' "$status" 1
check 'executable staged native survives invalid winner' "$(test -x "$scratch/native-staged/wap" && echo yes)" yes
mkdir -p "$scratch/directory-staged/ready" "$scratch/directory-cached/ready"
status=0
placed "$scratch/directory-staged" "$scratch/directory-output" ready >"$scratch/directory.log" 2>&1 || status=$?
check 'directory cannot be a completed output' "$status" 1
publication directory-winner directory-cached 1
check 'directory winner preserves staged output' "$(cat "$scratch/directory-winner/ready" 2>/dev/null)" staged
status=0
placed "$scratch/unfinished" "$scratch/published" ready >"$scratch/won.log" 2>&1 || status=$?
check 'skipped build accepts a completed competing build' "$status" 0
check 'skipped build keeps the competing output' "$(cat "$scratch/published/ready")" staged
exit "$failures"
