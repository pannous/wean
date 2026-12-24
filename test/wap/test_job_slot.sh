#!/usr/bin/env bash
# Job slots are fair (scripts/job-slot.sh): a freed slot goes to the oldest waiter, whose process lives, and an --alone
# run takes its place in the same queue, holding nothing until it is the oldest. Runs in a store of its own with a few
# slots, in seconds. Run it with bash test/wap/test_job_slot.sh
source "$(dirname "$0")/../native/checks.sh"
job_slot="$(cd "$(dirname "$0")/../.." && pwd)/scripts/job-slot.sh"
HOLD_SECONDS=3
WORK_SECONDS=0.4
ARRIVAL_SECONDS=0.3
POLL_SECONDS=0.05
source "$(dirname "$job_slot")/lib/platform.sh"
# the test's own store beside the machine's, outside every tree, and its runs started there: a run is a landing tree's
# only where it names one, so the test means the same in a landing tree
scratch="$slot_store/job-slot-test/$$"
mkdir -p "$scratch" && cd "$(dirname "$scratch")" || exit 1
trap 'rm -rf "$scratch"' EXIT

# fresh_store <slots>: an empty store of that many slots, the log empty
fresh_store() {
	rm -rf "$scratch"; mkdir -p "$scratch/job-slots"
	echo "$1" >"$scratch/job-slots/count"
	: >"$scratch/log"
}
# job_slot_run <name> [--alone]: a run logging when it starts and ends; its pid is waiter_pid
job_slot_run() {
	local name=$1
	shift
	WARP_COMPILER_STORE=$scratch "$job_slot" "$@" bash -c 'echo "start $0" >>"$1"; sleep '$WORK_SECONDS'; echo "end $0" >>"$1"' "$name" "$scratch/log" &
	waiter_pid=$!
	arrived $waiter_pid
}
# arrived <pid>: wait until the run of that job-slot.sh holds a slot or its place in the queue, or has ended, so the
# runs arrive in the test's order however loaded the machine
arrived() {
	until compgen -G "$scratch/job-slots/ticket.*.$1" >/dev/null || compgen -G "$scratch/job-slots/started.$1.*" >/dev/null || ! kill -0 "$1" 2>/dev/null; do sleep $POLL_SECONDS; done
}
# hold_slot: a run that keeps one slot until release_slots, so the runs after it queue
hold_slot() {
	: >"$scratch/gate"
	WARP_COMPILER_STORE=$scratch "$job_slot" bash -c 'while [ -e "$0" ]; do sleep '$POLL_SECONDS'; done' "$scratch/gate" &
	arrived $!
}
release_slots() { rm -f "$scratch/gate"; }
# the log as one line
log_line() { tr '\n' ' ' <"$scratch/log"; }

fresh_store 1
hold_slot
for name in A B C D; do job_slot_run $name; done
release_slots
wait
check "waiters run in the order they arrived" "$(log_line)" "start A end A start B end B start C end C start D end D "

fresh_store 1
hold_slot
for name in A B C D; do job_slot_run $name; [ $name != B ] || killed=$waiter_pid; done
kill -9 "$killed"
release_slots
wait
check "a waiter killed mid-queue is skipped, the next runs" "$(log_line)" "start A end A start C end C start D end D "

fresh_store 2
hold_slot
hold_slot
job_slot_run A
job_slot_run ALONE --alone
job_slot_run B
release_slots
wait
check "an --alone run waits its turn in the queue and runs by itself" "$(log_line)" "start A end A start ALONE end ALONE start B end B "

fresh_store 1
touch "$scratch/job-slots/started.$$.0"
dead=$(bash -c 'echo $$')
touch "$scratch/job-slots/started.$dead.0"
job_slot_run A
wait
check "a mark of a dead process is removed, one of a living process stays" "$(ls "$scratch/job-slots" | grep -c '^started\.')" "1"

fresh_store 2
for name in A B; do
	WARP_COMPILER_STORE=$scratch "$job_slot" bash -c 'WARP_COMPILER_STORE=$2 "$1" --alone bash -c "echo start $0 >>$3; sleep '$WORK_SECONDS'; echo end $0 >>$3" "$0"' "$name" "$job_slot" "$scratch" "$scratch/log" &
	sleep $ARRIVAL_SECONDS
done
wait
check "--alone runs inside slots of their own each run by itself, one after the other" "$(log_line)" "start A end A start B end B "

fresh_store 1
: >"$scratch/gate"
WARP_COMPILER_STORE=$scratch "$job_slot" bash -c 'while [ -e "$4" ]; do sleep '$POLL_SECONDS'; done; WARP_COMPILER_STORE=$2 "$1" --alone bash -c "echo start $0 >>$3; echo end $0 >>$3"' A "$job_slot" "$scratch" "$scratch/log" "$scratch/gate" &
arrived $!
job_slot_run B
release_slots
wait
check "an --alone run inside a slot goes before the runs queued behind its slot" "$(log_line)" "start A end A start B end B "

# the tools beside a compiler (scripts/lib/wap-beside.sh wap_tools_built) asked for by a run outside the slots, as
# test/wap/run.sh builds them, while the one slot's run asks for them too: both finish, a stand-in wap writing each tool
fresh_store 1
mkdir -p "$scratch/bin" "$scratch/compiler"
printf '#!/usr/bin/env bash\nsleep %s; touch "${@: -1}"\n' $WORK_SECONDS >"$scratch/bin/wap" && chmod +x "$scratch/bin/wap"
# tools_asked <name> <log> <pause>: the tools asked for after the pause, the name logged once they are there
tools_asked=(env PATH="$scratch/bin:$PATH" WARP_COMPILER_STORE="$scratch" bash -c 'sleep "$5"; source "$0" && wap_tools_built "$1" "$2" && echo "built $3" >>"$4"' "$(dirname "$job_slot")/lib/wap-beside.sh" "$(dirname "$job_slot")/.." "$scratch/compiler/wap.wasm")
WARP_COMPILER_STORE=$scratch "$job_slot" "${tools_asked[@]}" A "$scratch/log" $HOLD_SECONDS &
in_slot=$!
sleep $ARRIVAL_SECONDS
"${tools_asked[@]}" B "$scratch/log" 0 &
outside=$!
for second in $(seq 60); do kill -0 $in_slot 2>/dev/null || kill -0 $outside 2>/dev/null || break; sleep 1; done
check "the tools are built while a run outside the slots and the slot's run both ask for them" "$(sort "$scratch/log" | tr '\n' ' ')" "built A built B "
# a run stuck behind the lock is stopped whole, its process tree collected before any of it is killed
descendants() { local child; for child in $(pgrep -P "$1"); do echo "$child"; descendants "$child"; done; }
stuck=$(for run in $in_slot $outside; do echo $run; descendants $run; done)
kill $stuck 2>/dev/null
wait

# a run inside a slot whose parent chain to the slot's lock is broken (an orphan, as of a killed session, made here by a
# double fork) runs in the slot it inherited while that slot is held, never waiting for a second one
fresh_store 1
WARP_COMPILER_STORE=$scratch "$job_slot" bash -c '( "$1" bash -c "echo orphan ran >>$2" & ); sleep '$HOLD_SECONDS orphaned "$job_slot" "$scratch/log" &
holder=$!
for second in $(seq $((HOLD_SECONDS - 1))); do grep -q 'orphan ran' "$scratch/log" && break; sleep 1; done
check "an orphaned run inside a slot runs in that slot while it is held" "$(log_line)" "orphan ran "
wait $holder

# a run that only measures (--measure) takes its turn as it came, though other runs keep arriving after it
fresh_store 1
hold_slot
job_slot_run A
WARP_COMPILER_STORE=$scratch "$job_slot" --measure bash -c 'echo "start $0" >>"$1"; echo "end $0" >>"$1"' M "$scratch/log" &
arrived $!
for name in B C; do job_slot_run $name; done
release_slots
wait
check "a measuring run starts in its turn while other runs keep arriving" "$(log_line)" "start A end A start M end M start B end B start C end C "

# a landing tree's run (named by its folder or arguments, scripts/lib/platform.sh INTEGRATION_TREES) goes before the runs
# queued ahead of it, though it came last
fresh_store 1
hold_slot
for name in A B; do job_slot_run $name; done
landing_tree=${INTEGRATION_TREES[0]}
WARP_COMPILER_STORE=$scratch "$job_slot" bash -c 'echo "start $0" >>"$1"; echo "end $0" >>"$1"' L "$scratch/log" "$landing_tree/" &
until compgen -G "$scratch/job-slots/landing.*.$!" >/dev/null; do sleep $POLL_SECONDS; done
release_slots
wait
check "a landing tree's run goes before the runs queued ahead of it" "$(log_line)" "start L end L start A end A start B end B "

# two runs in two slots asking for the tools at once build two of them side by side, each tool under its own lock, a
# stand-in wap logging each compile, one longer than a waiter's retry
fresh_store 2
mkdir -p "$scratch/bin" "$scratch/compiler"
printf '#!/usr/bin/env bash\necho start >>"%s"; sleep %s; echo end >>"%s"; touch "${@: -1}"\n' "$scratch/log" $HOLD_SECONDS "$scratch/log" >"$scratch/bin/wap" && chmod +x "$scratch/bin/wap"
for name in A B; do WARP_COMPILER_STORE=$scratch "$job_slot" "${tools_asked[@]}" $name "$scratch/built" 0 & done
wait
check "two runs asking for the tools at once build two side by side" "$(head -2 "$scratch/log" | tr '\n' ' ')$(ls "$scratch/compiler" | grep -c '\.wasm$')" "start start $(source "$(dirname "$job_slot")/lib/wap-beside.sh" && echo ${#WAP_TOOLS[@]})"

# a tool that does not compile is compiled once: the runs after it fail at once with its error, a stand-in wap failing
fresh_store 1
mkdir -p "$scratch/bin" "$scratch/compiler"
printf '#!/usr/bin/env bash\necho compile >>"%s"; echo "passed the memory cap" >&2; exit 1\n' "$scratch/log" >"$scratch/bin/wap" && chmod +x "$scratch/bin/wap"
for name in A B; do "${tools_asked[@]}" $name "$scratch/built" 0 2>"$scratch/said.$name"; done
check "a tool that failed to compile is compiled once, the next run fails with its error" "$(grep -c compile "$scratch/log") $(grep -c 'passed the memory cap' "$scratch/said.B")" "1 1"

# a run that waits for a full slot, its output captured, carries nothing but its own output
fresh_store 1
hold_slot
WARP_COMPILER_STORE=$scratch "$job_slot" bash -c 'echo ran' >"$scratch/captured" 2>&1 &
arrived $!
release_slots
wait
check "a run that waited for its slot captures no wait line" "$(cat "$scratch/captured")" "ran"
exit $((failures > 0))
