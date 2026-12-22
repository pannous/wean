# wap-worker handover

- Worktree: /Volumes/Worktrees/callees-on-demand
- Branch: wip-walkless-d, tip e74c6aa53 (pushed to origin wip-walkless-d), based on main b21e4ca13
- The tip is a rehearsal, never a landing. It changes one line in wap/core/analyze/terms.wap: term_of reads only held_term,
  and the walk fallback is gone.

## Task: walkless group D (supervisor)
- Group D was never written down. The supervisor says: take the current walkless reds that aren't A, B or C.
  - A: fable-match's index Γ fix, now landed as 23f15abd7. My rehearsal base is older than that, so rebase before reading the reds as D.
  - B: t4e-port's #255, nat narrowing.
  - C: worker-5's last red, test_theory_elaborate "recursion on a list's rest's rest".
- Main with the walk: all 98 reds in theory_verify, theory_elaborate, theory_statements and theory_values are already in
  test/reds.txt. All 22 lines of the old walkless list (/Volumes/Worktrees/text-views/data/s7/walkless-cut-new.txt) pass on main.
- Running in the cloud (survives the reboot): land-cloud-walkless-d (e74c6aa53, the four theory areas). The report goes to
  origin/cloud-results/land-cloud-walkless-d (report.md, results.txt, build.tar.xz). My local watcher was stopped.

## Next
1. When the report lands, fetch it and compare its reds with test/reds.txt.
   - Strip the [OS] tags on both sides.
   - Match each check name to its test file with `check("<name>"` in the four test files.
   - The new reds minus A, B and C are group D. Main's results are in data/walkless-d/results.txt.
2. Write the list into notes/audit/s7-finish-plan.md under "walkless D (wap-worker)".
3. Send the supervisor each fix's shape before building it.
4. Delete land-cloud-walkless-d, cloud-results/land-cloud-walkless-d and cloud-claim/land-cloud-walkless-d.

Likely candidates (the supervisor's guess):
- the four theory_statements choice/let lines;
- theory_verify "a parameter's family type names the parameter before it".

The statements lines reassign a nat from int arithmetic, so check whether they overlap with B (#255) first.

## Waiting on
Nobody. Only the cloud report.
