#!/usr/bin/env bash
# scripts/branches.sh [--remove]: the fleet's branches against origin/main, as the supervisor's integration round reads
# them. A worktree whose branch holds nothing main lacks (merged, or every commit on main under another hash) is landed:
# listed, and with --remove its worktree and its branch, local and remote, go, when the tree is clean and untouched for
# a while; a fresh branch with no commit of its own is left alone. A branch whose oldest commit main lacks is older than
# STALE_HOURS is stale: no branch stays unmerged longer. Listed with its count and age; with --remove its tip is kept
# as the tag archive/<branch> on origin, then the branch goes, remote and local (its worktree too when untouched; a
# worktree in use is reported overdue for its owner to land now). Branches due within WARN_HOURS are listed as due.
set -uo pipefail
STALE_HOURS=12
WARN_HOURS=4
STATUS_LINES=20
# a tree changed this recently is someone's work in progress, never removed
UNTOUCHED_MINUTES=120
MAIN=origin/main
# trees that are never removed: the shared checkout and cowtree's donor
KEPT_TREES=("$(git rev-parse --show-toplevel)" /Volumes/Worktrees/wap)
remove=
[ "${1:-}" = --remove ] && remove=1
[ $# -le 1 ] && { [ $# = 0 ] || [ -n "$remove" ]; } || { echo "usage: scripts/branches.sh [--remove]" >&2; exit 2; }

git fetch -q origin --prune || exit 1
now=$(date +%s)

# how many of a branch's commits main lacks, counted by patch, so a commit landed under another hash counts as landed
unlanded() { git cherry "$MAIN" "$1" 2>/dev/null | grep -c '^+'; }
kept() { local tree; for tree in "${KEPT_TREES[@]}"; do [ "$1" = "$tree" ] && return 0; done; return 1; }
# a branch made from main with no commit of its own yet: a worker's fresh start, never landed work
FIRST_PARENTS_READ=3000
fresh() { [ "$(git rev-list --first-parent --max-count=$FIRST_PARENTS_READ "$MAIN" | grep -cx "$(git rev-parse "$1")")" != 0 ]; }
untouched() { [ -z "$(git -C "$1" status --short -uall)" ] && [ -z "$(find "$1" -type f -mmin -$UNTOUCHED_MINUTES -not -path '*/.git*' -not -path '*/data/*' -print -quit 2>/dev/null)" ]; }

worktree_report() {
	local tree=$1 branch=$2 tip=$3 changes count
	if ! changes=$(git -C "$tree" status --short -uall); then
		echo "  REVIEW $tree: cannot inspect working files"
		return
	fi
	if [ -n "$changes" ]; then
		echo "  REVIEW ${branch:-detached}  $tree: uncommitted source; commit useful work and hand it off"
		printf '%s\n' "$changes" | awk -v limit="$STATUS_LINES" 'NR <= limit {print "    " $0} END {if (NR > limit) print "    ... " NR - limit " more paths; inspect git status --short -uall in this tree"}'
	fi
	if [ -z "$branch" ]; then
		count=$(unlanded "$tip")
		[ "$count" = 0 ] || echo "  REVIEW detached $tip  +$count  $tree: commits not on main"
	fi
}

echo "working files (all registered worktrees, including fresh and detached):"
tree='' branch='' tip=''
while IFS= read -r -d '' field; do
	case "$field" in
		'worktree '*) tree=${field#worktree } ;;
		'branch '*) branch=${field#branch refs/heads/} ;;
		'HEAD '*) tip=${field#HEAD } ;;
		'') worktree_report "$tree" "$branch" "$tip"; tree='' branch='' tip='' ;;
	esac
done < <(git worktree list --porcelain -z)

echo "unmerged (all work branches, any age):"
git for-each-ref --format='%(refname:short)' refs/heads refs/remotes/origin |
while IFS= read -r ref; do
	case "$ref" in origin|origin/HEAD|"$MAIN"|origin/cloud-*|origin/land-cloud-*|origin/suite-running|main) continue ;; esac
	count=$(unlanded "$ref")
	[ "$count" = 0 ] || echo "  REVIEW $ref  +$count: commits not on main; check owner and handoff"
done

echo "landed (nothing main lacks):"
git worktree list --porcelain | awk '/^worktree /{tree=$2} /^branch /{sub("refs/heads/", "", $2); print tree, $2}' |
while read -r tree branch; do
	kept "$tree" && continue
	[ "$(unlanded "$branch")" = 0 ] && ! fresh "$branch" || continue
	if [ -z "$remove" ]; then echo "  $branch  $tree"
	elif untouched "$tree"; then
		git worktree remove "$tree" && git branch -D "$branch" >/dev/null && echo "  removed $branch  $tree"
		git ls-remote --exit-code --heads origin "$branch" >/dev/null && git push -q origin --delete "$branch"
	else echo "  kept $branch  $tree: changed in the last $UNTOUCHED_MINUTES min or not clean"; fi
done

# a local branch no worktree holds, whose commits are all on main: nobody's work any more
held=$(git worktree list --porcelain | awk '/^branch /{sub("refs/heads/", "", $2); print $2}')
git for-each-ref --format='%(refname:short)' refs/heads | while read -r branch; do
	[ "$branch" = main ] || grep -qx "$branch" <<<"$held" && continue
	[ "$(unlanded "$branch")" = 0 ] && ! fresh "$branch" || continue
	if [ -n "$remove" ]; then git branch -D "$branch" >/dev/null && echo "  removed $branch (no worktree)"; else echo "  $branch (no worktree)"; fi
done

echo "stale (unmerged for $STALE_HOURS h or more, due within $WARN_HOURS h):"
# the age of a branch's oldest commit main lacks, in hours: how long its work has waited unmerged
waited() { local oldest; oldest=$(git cherry "$MAIN" "$1" 2>/dev/null | awk '/^\+/{print $2; exit}'); [ -n "$oldest" ] && echo $(( (now - $(git log -1 --format=%ct "$oldest")) / 3600 )); }
# the tip kept on origin before the branch goes, under a name no earlier archive holds
archived() { local tag="archive/${1#origin/}"; git rev-parse -q --verify "refs/tags/$tag" >/dev/null && tag="$tag-$(date +%m%d%H%M)"; git tag "$tag" "$1" && git push -q origin "refs/tags/$tag" >&2 && echo "$tag"; }
git for-each-ref --format='%(refname:short)' refs/heads refs/remotes/origin |
while read -r ref; do
	case $ref in origin|origin/HEAD|"$MAIN"|origin/cloud-*|origin/land-cloud-*|origin/suite-running|main) continue ;; esac
	hours=$(waited "$ref") || continue
	[ $hours -ge $(( STALE_HOURS - WARN_HOURS )) ] || continue
	count=$(unlanded "$ref")
	if [ $hours -lt $STALE_HOURS ]; then echo "  due $ref  +$count  ${hours} h"; continue; fi
	[ -z "$remove" ] && { echo "  $ref  +$count  ${hours} h"; continue; }
	tree=$(git worktree list --porcelain | awk -v b="refs/heads/$ref" '/^worktree /{t=$2} $0=="branch "b{print t}')
	if [ -n "$tree" ] && { kept "$tree" || ! untouched "$tree"; }; then echo "  OVERDUE $ref  +$count  ${hours} h: worktree $tree in use, land it now"; continue; fi
	tag=$(archived "$ref") || { echo "  kept $ref: archiving failed"; continue; }
	case $ref in
		origin/*) git push -q origin --delete "${ref#origin/}" ;;
		*) [ -n "$tree" ] && git worktree remove "$tree"; git branch -D "$ref" >/dev/null ;;
	esac && echo "  removed $ref  +$count  ${hours} h, tip kept as $tag"
done
