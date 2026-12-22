#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCANNER=${1:-$ROOT/scripts/branches.sh}
mkdir -p "$ROOT/data/branch-review"
RUN=$(mktemp -d "$ROOT/data/branch-review/run.XXXXXX")
git init -q --bare "$RUN/origin.git"
git init -q -b main "$RUN/main"
git -C "$RUN/main" remote add origin "$RUN/origin.git"
printf 'baseline\n' > "$RUN/main/example.txt"
git -C "$RUN/main" add example.txt
git -C "$RUN/main" commit -qm 'test: baseline example'
git -C "$RUN/main" push -q -u origin main
git -C "$RUN/main" worktree add -q -b fresh "$RUN/fresh worker" main
printf 'uncommitted example\n' > "$RUN/fresh worker/example.wap"
git -C "$RUN/main" worktree add -q --detach "$RUN/detached worker" main
printf 'uncommitted proof\n' > "$RUN/detached worker/proof.lean"
git -C "$RUN/main" worktree add -q -b local-only "$RUN/local worker" main
printf 'committed example\n' > "$RUN/local worker/kept.wap"
git -C "$RUN/local worker" add kept.wap
git -C "$RUN/local worker" commit -qm 'test: preserve a local example'
git -C "$RUN/main" worktree add -q --detach "$RUN/detached commit" main
printf 'committed proof\n' > "$RUN/detached commit/kept.lean"
git -C "$RUN/detached commit" add kept.lean
git -C "$RUN/detached commit" commit -qm 'test: preserve a detached proof'
(cd "$RUN/main" && bash "$SCANNER") > "$RUN/report.txt"
grep -F "REVIEW fresh  $RUN/fresh worker: uncommitted source" "$RUN/report.txt"
grep -F '?? example.wap' "$RUN/report.txt"
grep -F "REVIEW detached  $RUN/detached worker: uncommitted source" "$RUN/report.txt"
grep -F '?? proof.lean' "$RUN/report.txt"
grep -F 'REVIEW local-only  +1: commits not on main' "$RUN/report.txt"
grep -F "  +1  $RUN/detached commit: commits not on main" "$RUN/report.txt"
test -f "$RUN/fresh worker/example.wap"
test -f "$RUN/detached worker/proof.lean"
git -C "$RUN/main" show-ref --verify --quiet refs/heads/local-only
printf 'branch review outcomes passed; fixtures retained in %s\n' "$RUN"
