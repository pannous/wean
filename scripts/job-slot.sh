#!/usr/bin/env bash
# scripts/job-slot.sh [--measure] [--alone] <command…>: the command run in one of the machine's job slots, niced, its output and exit status
# its own. Every wap test script and census run goes through it, from every worktree (test/wap/run.sh,
# ratchet_census.sh, vitals.py): it takes the first free slot of <store>/job-slots, job_slots() of them
# (scripts/lib/platform.sh), and waits for one when all are taken, saying so once. --measure: a run that only measures
# (typed-once, the census, vitals) takes a ticket like any other: its instruction counts do not depend on the load
set -uo pipefail
RETRY_SECONDS=1
# an --alone run that, the oldest in the queue, found no idle machine within this time gives up loudly, freeing the slots it held meanwhile
ALONE_WAIT_SECONDS=1800
# a run waiting this long for a slot names, once, what holds each slot, so a hang's report says what it waits on
HOLDERS_SAID_AFTER_SECONDS=600
# how long a run of wean lets wap's queue go first; then it takes one slot that frees, so a fleet that never rests does
# not hold it for ever
WAP_FIRST_SECONDS=900
# the runs of Wax (wap's new name) that wean never starts beside, whatever it waited: its census, its seed build, its whole suite (run.sh of no area)
# The name stands among the first words of such a run: a command that only mentions it further on, as a session does in its instructions, is none
WAP_HEAVY_RUNS='^ *[0-9]+ ([^ ]+ +){0,3}[^ ]*(ratchet_census\.sh|wax-census\.(wax|wasm)|refresh-seed\.sh|test/wax/run\.sh( --[a-z-]+)*$)'
source "$(dirname "$0")/lib/platform.sh"
source "$(dirname "$0")/lib/slots.sh"
[ $# -gt 0 ] || { echo "usage: job-slot.sh [--measure] [--alone] <command…>" >&2; exit 2; }
# in the machine's shared store wean's runs come after all of wap's (AGENTS.md: wap first); in a store of its own (a
# test's, or wean's on a day it has one) a run is a ticket like any other
slot_class=ticket
[ -n "${WARP_COMPILER_STORE:-}${own_slot:-}" ] || slot_class=wean
[ "$1" != --measure ] || shift
# a runaway command, past the memory or time cap, is killed and named (scripts/guarded.sh)
guarded="$(dirname "$0")/guarded.sh"
# without a lock command there are no slots: every command runs at once, an --alone one too
[ -n "${SLOT_LOCK:-}" ] || { [ "$1" = --alone ] && shift; exec nice -n 19 "$guarded" "$@"; }
# a landing tree's run (its build, hello, its areas) waits ahead of every other; in the shared store it has
# an extra slot too, which no other run takes: a store of its own (a test's) has exactly its count
landing=
! landing_run "$@" || { slot_class=landing; [ -n "${WARP_COMPILER_STORE:-}" ] || landing=1; }
# the slots this run may take, read again on each try, so a changed count reaches the runs already waiting: a landing
# run has one more
slots_read() { slots=$(job_slots) || exit 2; [ -z "$landing" ] || slots=$((slots + 1)); }
slots_read
jobs_folder=$slot_store/job-slots
# the start of the command line of a process holding a job slot
slot_holder="${SLOT_LOCK[*]} $jobs_folder/"
waited=
holders_said=
# says once that the run waits, and once more, after a long wait, what holds the slots
say_waiting() {
	# on a terminal only: a captured run's output (a check's, a census's) carries no wait line
	[ -n "$waited" ] || { [ -t 2 ] && echo "job-slot.sh: all $(job_slots) job slots taken, waiting" >&2; waited=$SECONDS; }
	[ -n "$holders_said" ] || [ $((SECONDS - waited)) -lt $HOLDERS_SAID_AFTER_SECONDS ] || { slot_holders >&2; holders_said=1; }
}
# each slot taken and the innermost commands of its process tree: what the slot's run is doing or waiting in
slot_holders() {
	echo "job-slot.sh: waited $((SECONDS - waited)) s; the slots are held by:"
	ps -A -o pid=,ppid=,command= | awk -v slot="$slot_holder" '
		{ pid = $1; parent[pid] = $2; $1 = $2 = ""; command[pid] = substr($0, 3); has_child[parent[pid]] = 1 }
		END {
			for (pid in command) if (index(command[pid], slot) == 1) held[pid] = substr(command[pid], length(slot) + 1, 2)
			for (pid in command) {
				# (the sampling of guarded.sh, its sleep, ps and awk, and a process ending are no part of what the slot does)
				if (pid in has_child || command[pid] ~ /^(\(|sleep [0-9.]+$|ps -A |awk -v root)/) continue
				for (up = parent[pid]; up > 1 && !(up in held); up = parent[up]);
				if (up in held) print "  slot " held[up] + 0 ": " substr(command[pid], 1, 200)
			}
		}' | sort
}
# the folder a process runs in, nothing if it has ended
folder_of() { if [ -d /proc/self ]; then readlink "/proc/$1/cwd"; else lsof -a -p "$1" -d cwd -Fn | sed -n 's/^n//p'; fi 2>/dev/null; }
# whether a heavy run of wap's goes on. One that runs in wean's folder is wean's own, this one's start perhaps, however it was
# called; one that ended meanwhile (a fork of this shell) is none
wap_heavy_run() {
	local pid
	for pid in $(ps -A -o pid=,command= | grep -E "$WAP_HEAVY_RUNS" | grep -v "$WEAN_TREE" | awk '{ print $1 }'); do
		case $(folder_of "$pid")/ in "$WEAN_TREE"/*) ;; *) ! ps -p "$pid" >/dev/null || return 0 ;; esac
	done
	return 1
}
# whether this run may take a slot now: the oldest of the queue; one of wean's also when it let wap go first long
# enough, but only one at a time and never beside wap's heavy runs
slot_turn() {
	[ "$slot_class" = wean ] || { slot_ticket_oldest "$jobs_folder"; return; }
	{ slot_ticket_oldest "$jobs_folder" || [ $((SECONDS - queued)) -ge $WAP_FIRST_SECONDS ]; } &&
		! wap_heavy_run &&
		! ps -A -o command= | grep -qE "^${SLOT_LOCK[*]} $jobs_folder/[0-9]+ .*$WEAN_TREE/"
}
# the command run in the slot that frees for the oldest waiter, its status; a landing run not yet the oldest tries its
# extra slot only
slot_waited() {
	slot_ticket_take "$jobs_folder"
	queued=$SECONDS
	while :; do
		slots_read
		if slot_turn; then slot_from=1; elif [ -n "$landing" ]; then slot_from=$slots; else slot_from=; fi
		if [ -n "$slot_from" ]; then
			slot_tried "$jobs_folder" "$slots" "$@"
			status=$?
			[ $slot_held = no ] || return $status
		fi
		say_waiting
		sleep $RETRY_SECONDS
	done
}
# how many slots are taken by runs doing something: all taken but those up the process chain of this run and those
# around another --alone run, which waits for the machine too
slots_busy() {
	ps -A -o pid=,ppid=,command= | awk -v slot="$slot_holder" -v me=$$ -v alone_run="job-slot.sh --(alone|holding) " '
		{ pid = $1; parent[pid] = $2; $1 = $2 = ""; command[pid] = substr($0, 3) }
		END {
			for (pid in command) if (index(command[pid], slot) == 1 && substr(command[pid], length(slot) + 1, 1) ~ /[0-9]/) taken[pid] = 1
			for (pid in command) if (pid == me || command[pid] ~ alone_run) for (up = pid; up > 1; up = parent[up]) delete taken[up]
			busy = 0; for (pid in taken) busy++; print busy
		}'
}
# whether a process this one runs under holds a job slot of this folder: the slot it inherited (slots.sh SLOT_HELD),
# which an orphan keeps as it keeps the slot's lock, where a parent chain to the lock is broken
slot_above() { [[ ${!SLOT_HELD:-} == "$jobs_folder/"* ]]; }
# --alone: the command runs once every slot is free but those held around idle runs (a measured run inside a test,
# whose instruction count grows with the machine's load). It takes its place in the queue and holds nothing until it is
# the oldest; then each slot is taken as it frees, no new job starting meanwhile as none is the oldest, and once none is
# free it runs when every slot still taken is held by its own process ancestry. Its ticket stays until it is done
alone_collecting() {
	local started=$SECONDS
	while :; do
		slots_read
		slot_ticket='' slot_tried "$jobs_folder" "$slots" "$0" --holding "$@"
		status=$?
		[ "$slot_held" = no ] || exit $status
		[ "$(slots_busy)" -gt 0 ] || { nice -n 19 "$guarded" "$@"; exit $?; }
		[ $((SECONDS - started)) -lt $ALONE_WAIT_SECONDS ] || {
			echo "job-slot.sh: --alone gave up after $((ALONE_WAIT_SECONDS / 60)) min: the machine never went idle ($*)" >&2; exit 75; }
		sleep $RETRY_SECONDS
	done
}
case $1 in
	--alone) shift
		# one inside a slot has queued since its test did: it heads the queue, so the slots drain for it
		if slot_above; then slot_ticket_take "$jobs_folder" 0; else slot_ticket_take "$jobs_folder"; fi
		until slot_ticket_oldest "$jobs_folder"; do say_waiting; sleep $RETRY_SECONDS; done
		alone_collecting "$@" ;;
	--holding) shift; alone_collecting "$@" ;;
esac
# a run inside one that holds a slot runs in that slot
! slot_above || exec nice -n 19 "$guarded" "$@"
slot_waited nice -n 19 "$guarded" "$@"
