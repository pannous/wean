#!/usr/bin/env bash
# scripts/install.sh: the native wap on PATH in step with main. Every push to main starts it, through
# the pre-push hook once the main checkout is fast-forwarded. In a tree of its own at main's tip: the tree's compiler and
# its native wap, taken from the build store where the pusher's tests left them for the same inputs (test/wap/compile.sh;
# built once on a miss), built into one standalone native wap (wap/extensions/native/build.sh --standalone), so the
# wap-seed/ beside the installed wap stays the seed the tests start from; checked (wap_staged_checked: 1+1, a program
# using files, test_hello), moved over the installed wap, the one before kept: a rollback is
#   mv -f ~/dev/bin/wap.previous ~/dev/bin/wap
# and warmed by a hello through it. The standalone carries the certificates scripts/certify.sh --install signed into the
# installed seed beside it, so a run of it reads them as the seed it unpacks. A tip whose compiler inputs and those
# certificates are the ones installed (a notes-only push) installs nothing.
# One run at a time (a lock): a second returns at once, and the running one loops while main moved past what it
# handled, installing the newest tip. A red becomes an urgent card naming the commits since the last good install.
# usage: scripts/install.sh [<commit>]   (<commit>: that one installed once, in place of main's tip; log:
# data/logs/install/install.log of the main checkout)
set -uo pipefail
INSTALLED=$HOME/dev/bin/wap
PREVIOUS=$INSTALLED.previous
# the seed folder beside it, where scripts/certify.sh --install signs the certificates the installed wap carries
INSTALLED_SEED=$(dirname "$INSTALLED")/wap-seed
# a folder beside the installed wap, so the move is a rename on its volume: the new wap with links to the seed folder and
# the runtime library beside the installed one, as test_hello finds them beside the wap on PATH
STAGING=$(dirname "$INSTALLED")/wap-staged
MAIN_CHECKOUT=$HOME/dev/angles/wap
TREE=/Volumes/Worktrees/wap-install
STATE=$MAIN_CHECKOUT/data/install
LOGS=$MAIN_CHECKOUT/data/logs/install
LOG=$LOGS/install.log
# what the installed wap is made of: a tip changing none of these installs nothing
INPUTS=(wap lib wap-seed.lock test/wap/compile.sh scripts/lib/wap-beside.sh scripts/install.sh)
DRIVER=wap/extensions/native/driver.wap
BUILD=wap/extensions/native/build.sh
CARD_COMMITS=15
# git acts on the trees named by -C, never on a hook's repository (the pusher's GIT_DIR)
unset $(git rev-parse --local-env-vars)
export PATH=$(dirname "$INSTALLED"):/opt/homebrew/bin:$PATH
script=$(cd "$(dirname "$0")" && pwd -P)/$(basename "$0")
source "$(dirname "$script")/lib/wap-beside.sh"
say() { echo "install: $(date '+%F %T') $*"; }

# --staged <scratch>, run in a job slot: the tree's standalone wap staged and checked; <scratch>/folder names the store
# folder it is of (the tree's native wap is built only where wasm2c is)
if [ "${1-}" = --staged ]; then
	scratch=$2
	command -v wasm2c >/dev/null || { echo "no wasm2c on PATH: no native wap is built" >&2; exit 1; }
	cd "$TREE" && source test/wap/compile.sh && wap=$(tools_built) || exit 1
	bin=$(dirname "$wap")
	folder=$(dirname "$bin")
	# the standalone carries the certificates certify.sh signed into the installed seed, by the seed folder it is built
	# of, so a re-sign builds it again
	wap_certified_copied "$INSTALLED_SEED" "$seed_folder" || exit 1
	standalone=$folder/standalone-$(wap_certified_digest "$seed_folder")
	if ! build_output_ready "$standalone/wap" -x; then
		wap_linked "$bin"
		mkdir -p "$standalone.$$" && "$TREE/$BUILD" --standalone --fast --wap "$wap" "$seed_folder/wap.wasm" "$TREE/$DRIVER" "$standalone.$$/wap" "${WAP_LINKED[@]}" >"$standalone.$$/build.log" 2>&1 \
			|| { echo "the standalone wap did not build: $(tail -3 "$standalone.$$/build.log")" >&2; rm -rf "$standalone.$$"; exit 1; }
		placed "$standalone.$$" "$standalone" wap -x || exit 1
	fi
	mkdir -p "$STAGING" && ln -sfn ../wap-seed "$STAGING/wap-seed" && ln -sfn ../lib "$STAGING/lib" &&
		cp "$standalone/wap" "$STAGING/wap.$$" && mv -f "$STAGING/wap.$$" "$STAGING/wap" || exit 1
	failed=$(wap_staged_checked "$STAGING/wap" "$TREE" "$scratch") || { echo "the staged wap $failed" >&2; exit 1; }
	echo "$folder" >"$scratch/folder"
	exit 0
fi

case ${1-} in -h | --help) sed -n '2,/^set /p' "$script" | sed '$d; s/^# \{0,1\}//'; exit 0 ;; -*) echo "usage: scripts/install.sh [<commit>]" >&2; exit 2 ;; esac
mkdir -p "$STATE" "$LOGS"
[ -t 1 ] && exec > >(tee -a "$LOG") 2>&1 || exec >>"$LOG" 2>&1
lock=$STATE/lock
if ! mkdir "$lock" 2>/dev/null; then
	holder=$(cat "$lock/pid" 2>/dev/null)
	kill -0 "$holder" 2>/dev/null && { say "run $holder installs main's newest tip; this one returns"; exit 0; }
	say "the lock of run $holder, which died, taken over"
fi
echo $$ >"$lock/pid"
trap 'rm -rf "$lock"' EXIT

installed() { cat "$STATE/installed" 2>/dev/null; }
handled() { cat "$STATE/handled" 2>/dev/null; }
# red <tip> <what>: said, and an urgent card naming the commits since the last good install
red() {
	local since commits
	since=$(installed)
	commits=$(git -C "$MAIN_CHECKOUT" log --format='%h %s' -n "$CARD_COMMITS" ${since:+$since..}"$1")
	say "RED at ${1:0:10}: $2"
	todo add --urgent --no-topic "install: main ${1:0:10} was not installed: $2" \
		-b "$(printf 'scripts/install.sh, log %s. The installed wap stays %s. Commits since:\n%s' "$LOG" "${since:0:10}" "$commits")"
}
# install <tip>: the tip's wap installed, unless its inputs are those installed
install() {
	local tip=$1 since start scratch folder certified
	since=$(installed)
	certified=$(wap_certified_digest "$INSTALLED_SEED")
	if [ -n "$since" ] && [ "$certified" = "$(cat "$STATE/certified" 2>/dev/null)" ] && git -C "$MAIN_CHECKOUT" diff --quiet "$since" "$tip" -- "${INPUTS[@]}"; then
		say "already at ${tip:0:10}: its compiler inputs and certificates are those of ${since:0:10}, installed"
		return
	fi
	{ [ -d "$TREE" ] || cowtree add --detach "$TREE" "$tip" >/dev/null; } && git -C "$TREE" checkout -q -f --detach "$tip" || { red "$tip" "its tree $TREE was not checked out"; return; }
	scratch=$(mktemp -d "$TREE/data/install.XXXXXX" 2>/dev/null || { mkdir -p "$TREE/data" && mktemp -d "$TREE/data/install.XXXXXX"; })
	start=$SECONDS
	say "${tip:0:10}: staging (the store's build, else one) in a job slot"
	"$(dirname "$script")/job-slot.sh" "$script" --staged "$scratch" >"$scratch/staged.log" 2>&1 ||
		{ red "$tip" "$(tail -3 "$scratch/staged.log" | tr '\n' ' ')"; rm -rf "$scratch"; return; }
	folder=$(cat "$scratch/folder")
	say "${tip:0:10}: built and checked in $((SECONDS - start)) s, of $folder"
	[ -e "$INSTALLED" ] && ln -f "$INSTALLED" "$PREVIOUS"
	mv -f "$STAGING/wap" "$INSTALLED" || { red "$tip" "the move over $INSTALLED failed"; rm -rf "$scratch"; return; }
	echo "$tip" >"$STATE/installed"
	echo "$certified" >"$STATE/certified"
	start=$SECONDS
	echo 'print "Hello"' >"$scratch/hello.wap"
	[ "$(cd "$scratch" && "$INSTALLED" hello.wap 2>&1)" = Hello ] && say "${tip:0:10}: installed $INSTALLED (rollback: mv -f $PREVIOUS $INSTALLED), warm: hello in $((SECONDS - start)) s" ||
		red "$tip" "the installed wap runs no hello"
	rm -rf "$scratch"
}

if [ -n "${1-}" ]; then
	tip=$(git -C "$MAIN_CHECKOUT" rev-parse --verify "$1^{commit}") || exit 2
	install "$tip"
	exit
fi
while :; do
	git -C "$MAIN_CHECKOUT" fetch -q --no-write-fetch-head origin main || { say "origin's main was not fetched"; exit 1; }
	tip=$(git -C "$MAIN_CHECKOUT" rev-parse refs/remotes/origin/main)
	[ "$tip" = "$(handled)" ] && { say "already at ${tip:0:10}: handled"; break; }
	install "$tip"
	echo "$tip" >"$STATE/handled"
done
