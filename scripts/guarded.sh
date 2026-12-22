#!/usr/bin/env bash
# scripts/guarded.sh [--memory-gb <n>] [--seconds <n>] <command…>: the command run, its output and exit status its own,
# unless it runs away: its processes together past the memory cap, or one of them, which waits on none of the others,
# past the time cap in CPU seconds, or alive WALL_FACTOR times that long (a hang that spends no CPU), every one of them is
# killed, and stderr names the cap and the culprit's command line (the input it was given). The time cap is a process's
# own, so a script of many short runs (test_self.sh) may take longer, and a build slowed by a loaded machine gets
# WALL_FACTOR times the cap before it is taken for a runaway. macOS enforces
# no memory rlimit (`ulimit -v` and `-d` are refused), so a watcher samples the command's process tree. Every job slot
# runs its command through it (scripts/job-slot.sh): on 2026-11-22 one runaway wap reached 90 GB on this 32 GB Mac
# and the out-of-memory killer took the terminal down with it
set -uo pipefail
source "$(dirname "$0")/lib/platform.sh"
MEMORY_CAP_GB=$SLOT_MEMORY_CAP_GB
TIME_CAP_SECONDS=1800   # one process's CPU seconds: the longest, wap1 compiling wap's compiler, takes about two minutes
WALL_FACTOR=4           # a process alive this many times the time cap is hung, whatever CPU it used
SAMPLE_SECONDS=1
RUNAWAY_STATUS=137      # as if killed by SIGKILL, which it was
MIN_BASH_MAJOR=5        # `wait -n -p` is bash 5's; macOS's /bin/bash is 3.2, found first on a bare PATH (cron's holds /opt/homebrew/bin)
[ "${BASH_VERSINFO[0]}" -ge "$MIN_BASH_MAJOR" ] || { echo "guarded.sh needs bash $MIN_BASH_MAJOR (brew install bash), found $BASH_VERSION" >&2; exit 2; }

while [ $# -gt 0 ]; do
	case $1 in
		--memory-gb) MEMORY_CAP_GB=$2; shift 2 ;;
		--seconds) TIME_CAP_SECONDS=$2; shift 2 ;;
		*) break ;;
	esac
done
[ $# -gt 0 ] || { echo "usage: guarded.sh [--memory-gb <n>] [--seconds <n>] <command…>" >&2; exit 2; }

# the process tree under <root>, four lines: its resident kilobytes in all, the CPU seconds of its busiest process that
# waits on none of the others, the seconds alive of its oldest such process, its pids; the largest one's command line;
# the busiest one's; the oldest one's
tree_of() {
	ps -A -o pid=,ppid=,rss=,time=,etime=,command= | awk -v root="$1" '
		# ps writes a CPU or an elapsed time as [[days-]hours:]minutes:seconds[.hundredths]
		function seconds_of(elapsed,   parts, count, days) {
			days = 0
			if (index(elapsed, "-")) { split(elapsed, parts, "-"); days = parts[1]; elapsed = parts[2] }
			count = split(elapsed, parts, ":")
			return days * 86400 + (count == 3 ? parts[1] * 3600 + parts[2] * 60 + parts[3] : parts[1] * 60 + parts[2])
		}
		{ pid = $1; parent[pid] = $2; resident[pid] = $3; cpu[pid] = seconds_of($4); age[pid] = seconds_of($5)
		  sub(/^ *[0-9]+ +[0-9]+ +[0-9]+ +[0-9:.-]+ +[0-9:.-]+ /, ""); line[pid] = $0 }
		END {
			if (!(root in parent)) exit
			inside[root] = 1
			do { grown = 0; for (p in parent) if (!(p in inside) && (parent[p] in inside)) { inside[p] = 1; grown = 1 } } while (grown)
			for (p in inside) if (p != root) waiting[parent[p]] = 1
			for (p in inside) {
				# none is older than the command it came from: a process born as ps reads the clock can show a wrapped age
				if (age[p] > age[root]) age[p] = age[root]
				total += resident[p]; pids = pids " " p
				if (resident[p] >= most) { most = resident[p]; largest = line[p] }
				if (p in waiting) continue
				if (cpu[p] >= busiest_cpu) { busiest_cpu = cpu[p]; busiest = line[p] }
				if (age[p] >= oldest_age) { oldest_age = age[p]; oldest = line[p] }
			}
			print total, most, int(busiest_cpu), int(oldest_age), pids; print largest; print busiest; print oldest
		}'
}

gigabytes() { awk "BEGIN { printf \"%.1f\", $1 / 1024 / 1024 }"; }
# who holds the memory: one process past the cap alone, a runaway, or the tree's processes together, none past it
memory_holder() {
	[ "$most_kilobytes" -gt $((MEMORY_CAP_GB * 1024 * 1024)) ] && echo "Its runaway process: $largest" ||
		echo "The tree took it together, no process past the cap alone (${#pids[@]} processes; the largest, $(gigabytes "$most_kilobytes") GB: $largest)"
}

"$@" &
command_pid=$!
while :; do
	sleep "$SAMPLE_SECONDS" & sleeper=$!
	wait -n -p ended "$command_pid" "$sleeper"
	status=$?
	[ "$ended" = "$command_pid" ] && { kill "$sleeper" 2>/dev/null; exit $status; }
	{ read -r kilobytes most_kilobytes busiest_seconds oldest_seconds pids_line; read -r largest; read -r busiest; read -r oldest; } < <(tree_of "$command_pid")
	read -r -a pids <<<"${pids_line:-}"
	runaway=
	[ "${kilobytes:-0}" -gt $((MEMORY_CAP_GB * 1024 * 1024)) ] && runaway="took $(gigabytes "$kilobytes") GB, past the cap of $MEMORY_CAP_GB GB. $(memory_holder)"
	[ "${busiest_seconds:-0}" -gt "$TIME_CAP_SECONDS" ] && runaway="ran a process's CPU time past the cap of $TIME_CAP_SECONDS s: $busiest"
	[ "${oldest_seconds:-0}" -gt $((WALL_FACTOR * TIME_CAP_SECONDS)) ] && runaway="kept a process alive $WALL_FACTOR times past the cap of $TIME_CAP_SECONDS s: $oldest"
	[ -n "$runaway" ] || continue
	kill -9 "${pids[@]}" 2>/dev/null
	echo "guarded.sh: killed a runaway: it $runaway" >&2
	wait "$command_pid" 2>/dev/null
	exit $RUNAWAY_STATUS
done
