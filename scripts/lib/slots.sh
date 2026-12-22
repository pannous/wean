# The machine-wide slots job-slot.sh shares out to wap tests and censuses: one lock file a slot in a folder of the
# store, held while its command runs (source it)
LOCK_HELD_ELSEWHERE=75  # a slot lock's status when another process holds it
# the variable a slot's command inherits naming the slot it runs in, <folder>/<slot>, as every process under it inherits
# the slot's lock: one there runs in that slot (job-slot.sh slot_above), never waiting for a second one
SLOT_HELD=JOB_SLOT_HELD
# the system's lock command, BSD lockf, else util-linux flock: SLOT_LOCK runs a command holding a file's lock, trying
# once and exiting LOCK_HELD_ELSEWHERE where another holds it (job-slot.sh knows the runs holding slots by this command
# line); QUEUE_LOCK waits for the lock and keeps the file; TRY_LOCK keeps it too, trying once as SLOT_LOCK does, so it
# shares a file with QUEUE_LOCK. None is set on a system of no lock command
if command -v lockf >/dev/null; then SLOT_LOCK=(lockf -s -t 0); QUEUE_LOCK=(lockf -k -s); TRY_LOCK=(lockf -k -s -t 0)
elif command -v flock >/dev/null; then SLOT_LOCK=(flock -n -E "$LOCK_HELD_ELSEWHERE"); QUEUE_LOCK=(flock); TRY_LOCK=("${SLOT_LOCK[@]}"); fi
# the queue of waiters: a ticket file <folder>/ticket.<number>.<pid>, numbers counted up under a lock; a freed slot
# goes to the oldest ticket whose process lives
TICKET_COUNTER=next
TICKET_DIGITS=9
# the classes of waiters, served in this order: a landing tree's run, the scarce one, then every other of wap's (a build,
# a test, a measure), then wean's, which wap's own copy of this list does not know; a class gets a slot only while none
# before waits
TICKET_CLASSES=(landing ticket wean)
alive() { kill -0 "$1" 2>/dev/null; }
# slot_ticket_take <folder> [number]: slot_ticket is this process's new place in the queue (at its end, or at the given
# number: 0 is its head), removed when its command starts (slot_tried) or the process ends
slot_ticket_take() {
	local number=${2:-}
	mkdir -p "$1"
	[ -n "$number" ] || number=$("${QUEUE_LOCK[@]}" "$1/$TICKET_COUNTER" sh -c 'n=$(cat "$0"); n=$((n + 1)); echo "$n" >"$0"; echo "$n"' "$1/$TICKET_COUNTER")
	slot_ticket=$(printf '%s/%s.%0*d.%d' "$1" "${slot_class:-ticket}" $TICKET_DIGITS "$number" $$)
	: >"$slot_ticket"
	trap 'rm -f "$slot_ticket"' EXIT
}
# slot_ticket_oldest <folder>: whether this process's ticket is the first of a living process, the classes in their
# order and each class by age; dead ones are removed
slot_ticket_oldest() {
	local class ticket
	for class in "${TICKET_CLASSES[@]}"; do
		for ticket in "$1/$class".*; do
			[ -e "$ticket" ] || continue
			alive "${ticket##*.}" || { rm -f "$ticket"; continue; }
			[ "$ticket" = "$slot_ticket" ]
			return
		done
	done
	return 1
}
# slot_tried <folder> <count> <command…>: the command run under the first free one of the folder's slots from slot_from
# (default the first), its status; slot_held is no when every slot was taken and nothing ran. A command that itself
# exits 75 is told apart by the mark it leaves on starting, which also removes slot_ticket when set. Marks of dead
# processes are removed
slot_tried() {
	local folder=$1 count=$2 slot status started mark
	shift 2
	mkdir -p "$folder"
	for mark in "$folder"/started.*; do
		[ -e "$mark" ] || continue
		alive "$(cut -d. -f2 <<<"${mark##*/}")" || rm -f "$mark"
	done
	started=$folder/started.$$.$RANDOM
	for slot in $(seq "${slot_from:-1}" "$count"); do
		"${SLOT_LOCK[@]}" "$folder/$slot" env "$SLOT_HELD=$folder/$slot" sh -c ': >"$0"; rm -f "$1"; shift; exec "$@"' "$started" "${slot_ticket:-}" "$@"
		status=$?
		if [ $status != $LOCK_HELD_ELSEWHERE ] || [ -e "$started" ]; then
			rm -f "$started"
			slot_held=yes
			return $status
		fi
	done
	slot_held=no
	return $LOCK_HELD_ELSEWHERE
}
