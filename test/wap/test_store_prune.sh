#!/usr/bin/env bash
# The store of built compilers keeps its newest folders and the recent ones, and any a process works in
# (scripts/lib/platform.sh wap_store_pruned). Runs in a store of its own, in seconds. Run it with bash test/wap/test_store_prune.sh
source "$(dirname "$0")/../native/checks.sh"
tree="$(cd "$(dirname "$0")/../.." && pwd)"
source "$tree/scripts/lib/wap-beside.sh"
source "$tree/scripts/lib/platform.sh"
OLD_FOLDERS=$((WAP_STORE_KEPT_COUNT + 10))
scratch="$tree/data/store-prune-test/$$"
trap 'rm -rf "$scratch"' EXIT
store="$scratch/store"
mkdir -p "$store"
# old folders, each an hour younger than the one before; the oldest is one a process works in
for ((n = 1; n <= OLD_FOLDERS; n++)); do
	mkdir "$store/wap1-old$(printf %03d $n)" && touch -t "2020010$((1 + n / 24))$(printf %02d $((n % 24)))00" "$store/wap1-old$(printf %03d $n)"
done
mkdir "$store/wap1-recent"
(cd "$store/wap1-old001" && exec sleep 120) &
worker=$!
sleep 0.5
total=$((OLD_FOLDERS + 1))
beyond=$((total - WAP_STORE_KEPT_COUNT - 1))
# a dry run lists the compilers beyond the kept ones, but the one a process works in, and removes none
listed=$(wap_store_pruned --dry-run "$store" | wc -l | tr -d ' ')
check "a dry run lists the old compilers and removes none" "$listed $(ls "$store" | wc -l | tr -d ' ')" "$beyond $total"
removed=$(wap_store_pruned "$store" | wc -l | tr -d ' ')
left=$(ls "$store" | wc -l | tr -d ' ')
kept=$(echo $(test -d "$store/wap1-old001" && echo process-kept; test -d "$store/wap1-recent" && echo recent-kept))
kill $worker
wait $worker 2>/dev/null
check "a store beyond its kept count loses its old compilers" "$removed" "$beyond"
check "the compiler a process works in stays, and so does the newest" "$left $kept" "$((total - beyond)) process-kept recent-kept"
exit $((failures > 0))
