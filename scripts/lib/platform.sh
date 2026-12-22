# scripts/lib/platform.sh: where the machine-wide job slots live and how many there are (sourced by job-slot.sh); the
# store is the one warp's sessions share on this machine, so wap's and warp's runs take slots from one count
if [ "$(uname)" = Darwin ]; then slot_store=${WARP_COMPILER_STORE:-/Volumes/Build/compilers}
elif [ -d /workspace/warp-store ]; then slot_store=${WARP_COMPILER_STORE:-/workspace/warp-store}  # the box's, shared by its agents
else slot_store=${WARP_COMPILER_STORE:-$HOME/.cache/warp/compilers}; fi
# the root of this tree: everything wean builds, installs or logs stays below it, never in wap's tree, its store or ~/dev/bin
WEAN_TREE=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
# the days the user gave wean a slot of its own beside wap's: then its runs wait for each other only, one at a time.
# On any other day they queue in the shared store behind wap's (scripts/job-slot.sh)
OWN_SLOT_DAYS=(2026-12-22)
own_slot=
if [ -z "${WARP_COMPILER_STORE:-}" ] && [[ " ${OWN_SLOT_DAYS[*]} " == *" $(date +%F) "* ]]; then
	own_slot=1 slot_store=$WEAN_TREE/data
	mkdir -p "$slot_store/job-slots" && echo 1 >"$slot_store/job-slots/count"
fi
# the integrator's landing trees, warp's and wap's: their runs may take one more job slot, which no other run takes, so
# a landing never starves (a tree whose name only starts the same, integrate2, is no landing tree), and run all their
# tests at once
INTEGRATION_TREES=(/Volumes/Worktrees/integrate /Volumes/Worktrees/wap-land /Volumes/Worktrees/integ-remerge /Volumes/Worktrees/bisect-records /Volumes/Worktrees/integ2 /Volumes/Worktrees/integ2c)
# whether a run with this working folder and command line belongs to a landing tree
landing_run() {
	local tree
	for tree in "${INTEGRATION_TREES[@]}"; do [[ " $PWD/ $*/" == *" $tree/"* ]] && return 0; done
	return 1
}
# how many tests one run starts at once: on the Mac a worker's tree runs one at a time, its heavy runs going to the
# cloud (notes/agents/procedure.md); a landing tree, and any other machine, uses all cores but FREE_CORES
test_runners() {
	if [ "$(uname)" = Darwin ] && ! landing_run "$@"; then echo 1; else echo $(( $(getconf _NPROCESSORS_ONLN) - FREE_CORES )); fi
}
# wean's seed: a native wap with its wap-seed/ and lib/ beside it, fetched from its release or copied from
# another folder (scripts/refresh-seed.sh --fetch, --adopt), then built by wean itself. It is put before every other wap on PATH once: what a test puts before it stays
WEAN_SEED=$WEAN_TREE/data/seed
[ "${WEAN_SEED_LEADS:-}" = "$WEAN_SEED" ] || export WEAN_SEED_LEADS=$WEAN_SEED PATH=$WEAN_SEED:$PATH
# seed_required: ends the script where wean has no seed: another wap on PATH is never used in its place
seed_required() { [ -x "$WEAN_SEED/wap" ] && [ -f "$WEAN_SEED/wap-seed/wap.wasm" ] || { echo "no seed at $WEAN_SEED: scripts/refresh-seed.sh --fetch gets the one $WEAN_TREE/wap-seed.lock names" >&2; exit 2; }; }
# the compilers built from this tree, each in a folder named by the hash of its inputs (test/wap/compile.sh)
WAP_STORE=$WEAN_TREE/data/builds
# wap_store_found: the store's real path
wap_store_found() { mkdir -p "$WAP_STORE" && (cd -P "$WAP_STORE" && pwd -P); }
# the compilers the store keeps: the newest WAP_STORE_KEPT_COUNT, and every one younger than WAP_STORE_KEPT_HOURS
WAP_STORE_KEPT_COUNT=4
WAP_STORE_KEPT_HOURS=2
# wap_store_pruned [--dry-run] [<store>]: the store's compiler folders (wap1-*) beyond the kept ones removed, each one
# printed; a folder a process has open (its files, its working folder), or the installed wap or its seed lives in, stays.
# --dry-run only prints them. test/wap/compile.sh runs it after each build, so the store never outgrows its volume
wap_store_pruned() {
	local dry= store folder name index=0 protected
	[ "${1-}" = --dry-run ] && { dry=1; shift; }
	store=${1:-$(wap_store_found)} || return 1
	protected=$({
		lsof -w -Fn 2>/dev/null | awk -v store="$store/" 'index(substr($0, 2), store) == 1 { split(substr($0, 2 + length(store)), part, "/"); print part[1] }'
		for folder in "$(command -v wap)" "$(wap_seed_found)"; do readlink -f "$folder"; done | awk -v store="$store/" 'index($0, store) == 1 { split(substr($0, 1 + length(store)), part, "/"); print part[1] }'
	} | sort -u)
	while IFS= read -r folder; do
		index=$((index + 1)); name=${folder##*/}
		[ "$index" -le "$WAP_STORE_KEPT_COUNT" ] && continue
		[ -n "$(find "$folder" -maxdepth 0 -mmin "-$((WAP_STORE_KEPT_HOURS * 60))")" ] && continue
		[[ $'\n'$protected$'\n' == *$'\n'$name$'\n'* ]] && continue
		echo "$folder"
		[ -n "$dry" ] || rm -rf "$folder"
	done < <(ls -dt "$store"/wap1-* 2>/dev/null)
}
# the folder a tree's test runs go in, and its compilers where no store is, by its real path: a module's WASI follows no
# link to an absolute path (data/ is often one, to a scratch volume)
WAP_TREE_DATA=data/wap-tests
wap_tree_data() { mkdir -p "$1/$WAP_TREE_DATA" && (cd -P "$1/$WAP_TREE_DATA" && pwd -P); }
# wap_builds_found <tree>: where the tree's compilers are built: the store, else the tree's own data
wap_builds_found() { wap_store_found || wap_tree_data "$1"; }
build_output_ready() { [ -f "$1" ] && [ -s "$1" ] && test "${2:--s}" "$1"; }
# placed <built> <folder>: the built folder put in place whole by one rename, unless another build, in this tree or
# another, put the folder there first: that one stays, the same bytes, and this one goes
placed() {
	local error="no completed $3"
	if build_output_ready "$1/$3" "${4:--s}"; then
		error=$(perl -e 'rename $ARGV[0], $ARGV[1] or die "$!\n"' "$1" "$2" 2>&1) && return 0
	fi
	build_output_ready "$2/$3" "${4:--s}" && { rm -rf "$1"; return; }
	echo "placed: cannot publish $1 to $2: $error; $1 retained" >&2
	return 1
}
# how many test and census jobs run at once machine-wide, from every worktree: all cores but FREE_CORES, and no more
# than the memory left after MEMORY_RESERVED holds at JOB_PEAK_MEMORY each (a compile of wap fills its 4 GB GC heap,
# run.wap heap_mb, and peaks at 4.3 GB), or
# <store>/job-slots/count when present (43 parallel test runs of ten workers drove the load to 106)
FREE_CORES=2
JOB_PEAK_MEMORY=$((4608 * 1024 * 1024))
MEMORY_RESERVED=$((8 * 1024 * 1024 * 1024))
# one slot's memory budget, which its command's processes share (scripts/guarded.sh): twice a compile's peak; past it a
# command runs away
SLOT_MEMORY_CAP_GB=$((2 * JOB_PEAK_MEMORY / 1024 / 1024 / 1024))
# how many compiles one slot runs side by side within its budget, at most the machine's job slots
slot_compiles() {
	local by_memory=$(( SLOT_MEMORY_CAP_GB * 1024 * 1024 * 1024 / JOB_PEAK_MEMORY )) slots
	slots=$(job_slots) || return 1
	echo $(( slots < by_memory ? slots : by_memory ))
}
# by full path: cron's PATH has no /usr/sbin
memory_bytes() { /usr/sbin/sysctl -n hw.memsize 2>/dev/null || awk '$1 == "MemTotal:" { print $2 * 1024 }' /proc/meminfo; }
job_slots() {
	cat "$slot_store/job-slots/count" 2>/dev/null && return
	local by_cores=$(( $(getconf _NPROCESSORS_ONLN) - FREE_CORES )) by_memory=$(( ($(memory_bytes) - MEMORY_RESERVED) / JOB_PEAK_MEMORY ))
	local slots=$(( by_cores < by_memory ? by_cores : by_memory ))
	[ "$slots" -ge 1 ] || { echo "job_slots: $slots job slots (cores $by_cores, memory $by_memory): memory_bytes or getconf read nothing; write a count to $slot_store/job-slots/count" >&2; return 1; }
	echo "$slots"
}
