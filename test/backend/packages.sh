#!/usr/bin/env bash
# test/backend/packages.sh: packages that others wrote for Lean (test/backend/packages.txt), built by wean's lake and by Lean's.
#   packages.sh [--narrow] [--results <rows>] [--programs <folder>] [<package>…]   without names: all of them
#   packages.sh --list   only names them
# A row for each module: its files are to be those that Lean makes, and what it says, tests included, is to be what Lean says; and
# one for each command that packages.txt runs. Each package stands twice in data/packages, once for wean of a width and once for Lean; what is
# built stays there, so a second run takes up where the first stopped. --programs: another copy of the folder wean.
# A line for each row that is not alike, by its cause, then the counts. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
. "$(dirname "$0")/programs.sh"
PACKAGES=$TREE/test/backend/packages.txt
GITHUB=https://github.com
ground=$TREE/data/packages
# the Mac is shared: few at a time there, a machine of the cloud is all ours
case $(uname) in Darwin) RUNNERS=${RUNNERS:-2} ;; *) RUNNERS=${RUNNERS:-$(nproc)} ;; esac
PACKAGE_SECONDS=10800
COMMAND_SECONDS=3600
STACK_KB=65520
# lake's own lines, whose order and times vary
PROGRESS='^[^ ]* \[[0-9]*/[0-9]*\] \|^Build completed'
# the exit of a program that a signal ended is above this
SIGNALLED=128
# who builds, each in a folder of that name, which are all of one length (same_build.py); Lean's is the same for wean of either width
own=wean
[ ${#NARROW[@]} -eq 0 ] || own=thin
SIDES=(lean $own)
programs=$place/wean rows=$ground/rows-$own.tsv

die() { echo "packages.sh: $*" >&2; exit 2; }
fieldOf() { awk -v name="$1" -v field="$2" '$1 == "package" && $2 == name { print $field }' "$PACKAGES"; } # <package> <field>
targetsOf() { awk -v name="$1" '$1 == "package" && $2 == name { for (i = 7; i <= NF; i++) print $i }' "$PACKAGES"; }
variedIn() { awk -v name="$1" '$1 == "varies" && $2 == name { print $3 }' "$PACKAGES"; } # <package>: modules that Lean makes otherwise each time
neededBy() { local needed; needed=$(fieldOf "$1" 6); [ "$needed" = - ] || tr , '\n' <<<"$needed"; }
row() { printf '%s\t%s\t%s\n' "$1" "$2" "$(tr '\t\n' '  ' <<<"${3:-}" | cut -c1-300)"; }

fetch() { # <package>: its revision, for each side
	local side at revision
	revision=$(fieldOf "$1" 4)
	for side in "${SIDES[@]}"; do
		at=$ground/$side/$1
		[ "$(git -C "$at" rev-parse HEAD 2>/dev/null)" != "$revision" ] || continue
		[ ! -e "$at" ] || die "$at is not at $revision"
		git clone -q --depth 1 --branch "$(fieldOf "$1" 5)" "$GITHUB/$(fieldOf "$1" 3).git" "$at" 2>/dev/null || die "$1 cannot be fetched"
		[ "$(git -C "$at" rev-parse HEAD)" = "$revision" ] || die "$1: the tag $(fieldOf "$1" 5) is no longer $revision"
	done
}
overrides() { # <side> <package>: what it needs is taken from beside it, where it is built already
	local needed entries=
	for needed in $(neededBy "$2"); do
		entries+="${entries:+,}{\"type\":\"path\",\"name\":\"$needed\",\"dir\":\"$ground/$1/$needed\",\"inherited\":false}"
	done
	echo "{\"version\":\"1.1.0\",\"packages\":[$entries]}"
}
inSide() { # <side> <package> <seconds> <argument of lake>…
	local side=$1 package=$2 seconds=$3 bin=$programs/bin
	shift 3
	[ "$side" != lean ] || bin=$shipped
	(
		cd "$ground/$side/$package" || exit
		unset LEAN_PATH LEAN_SYSROOT
		export PATH=$ground/refused:$bin:$PATH LEAN_NUM_THREADS=$RUNNERS
		overrides "$side" "$package" >.lake-overrides.json
		ulimit -s $STACK_KB
		nice timeout "$seconds" lake --no-ansi --no-cache --packages=.lake-overrides.json "$@"
	) </dev/null
}
compareCommand() { # <package> <number> <argument of lake>…
	local package=$1 at=$ground/command-$1-$2 side status=0 crashed=
	shift 2
	for side in "${SIDES[@]}"; do
		rm -f "$at.$side"*
		status=0
		inSide "$side" "$package" "$COMMAND_SECONDS" "${@//%out%/$at.$side}" >"$at.$side" 2>&1 || status=$?
		[ "$side" != lean ] || [ $status -le $SIGNALLED ] || crashed=$status
		{ grep -v "$PROGRESS" "$at.$side"; echo "exit $status"; find "$ground" -maxdepth 1 -name "${at##*/}.$side.*" -exec cat {} +; } |
			sed "s#$ground/$side/#<>/#g;s#$at.$side#<out>#g" >"$at.$side-said"
	done
	if [ -n "$crashed" ]; then row left-out "$package: lake $*" "Lean's own program crashes, exit $crashed; wean's: $(tail -n 3 "$at.$own-said")"
	elif cmp -s "$at.lean-said" "$at.$own-said"; then row alike "$package: lake $*"; else row differs "$package: lake $*" "$(diff "$at.lean-said" "$at.$own-said" | head -n 6)"; fi
}
one() { # <package>: its rows
	local package=$1 side number=0 said status ends=()
	for side in "${SIDES[@]}"; do
		status=0
		# shellcheck disable=SC2046
		inSide "$side" "$package" "$PACKAGE_SECONDS" build $(targetsOf "$package") >"$ground/$side/$package.log" 2>&1 || status=$?
		echo "$package by $side: exit $status, $(tail -n 1 "$ground/$side/$package.log")" >&2
		ends+=("$status")
	done
	if [ "${ends[0]}" = "${ends[1]}" ]; then row alike "$package: the build"; else row differs "$package: the build" "exit ${ends[1]}, Lean's exit ${ends[0]}: $(grep -m3 '^✖\|error' "$ground/$own/$package.log")"; fi
	while read -r _ _ said; do
		number=$((number + 1))
		# shellcheck disable=SC2086
		compareCommand "$package" $number $said
	done < <(awk -v name="$package" '$1 == "run" && $2 == name' "$PACKAGES")
	# last, for the commands make modules too, and Lean's side may have them from a run with wean of the other width
	# shellcheck disable=SC2046
	python3 -B "$TREE/test/backend/same_build.py" "$ground/$own" "$ground/lean" "$package" $(variedIn "$package")
}

while :; do
	case ${1:-} in
	--results) rows=$2; shift 2 ;;
	--programs) programs=$(cd "$2" && pwd) || exit 2; shift 2 ;;
	--list) awk '$1 == "package" { print $2 }' "$PACKAGES"; exit ;;
	*) break ;;
	esac
done
[ $# -gt 0 ] || while IFS= read -r package; do set -- "$@" "$package"; done < <(bash "$0" --list)
[ -s "$programs/bin/lake.cwasm" ] || die "there is no lake of wean in $programs: scripts/wasm.sh lake makes it"
mkdir -p "${SIDES[@]/#/$ground/}" "$ground/refused"
# what a package may not start here
for tool in npm npx; do
	printf '#!/bin/sh\necho "packages.sh: %s is not run here" >&2\nexit 1\n' $tool >"$ground/refused/$tool"
	chmod +x "$ground/refused/$tool"
done
: >"$rows.part"
for package; do
	[ -n "$(fieldOf "$package" 3)" ] || die "$package is not in $PACKAGES"
	for needed in $(neededBy "$package"); do fetch "$needed"; done
	fetch "$package"
	one "$package" >>"$rows.part"
done
bash "$TREE/test/backend/compare.sh" --results "$rows" --summary <"$rows.part"
code=$?
rm "$rows.part"
exit $code
