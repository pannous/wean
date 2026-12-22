# Procedure: branches, tests, cards, handoff  

Startup reading for every role that takes cards or touches branches (AGENTS.md "Rules for every wap session"); the  
others look things up here when a task needs them.  

## Where to work  
- Every change, notes, wiki, scripts and tests included, in your own worktree, never in the shared main checkout  
  /Users/me/dev/angles/wap: from it `cowtree add -b <card> /Volumes/Worktrees/<card> origin/main`, branch named as the  
  card (Codex branches use `codex/<card>`). A Codex worker attaches that existing path with `attach_worktree`; every command explicitly uses the worktree root as its working directory. Verify `git rev-parse --show-toplevel` before editing. An attachment receipt alone is not proof the chat's displayed cwd changed. Other clients use EnterWorktree with `path` (load  
  it with ToolSearch "select:EnterWorktree,ExitWorktree"), and ExitWorktree `keep` when the card is handed off,  
  before entering the next one. Inside, compound commands (`;` chains, `<(…)`, a `cd`) and git on another tree are  
  refused: a temporary diagnostic script goes under the tree's probes/, another tree waits for ExitWorktree. Commit your own paths by name (`git commit -- <paths>`), then `git fetch --no-write-fetch-head origin main &&  
  git rebase --rebase-merges origin/main` (never `git pull`, never a stash). A branch moves to a newer main by that rebase in place  
  and `git push --force-with-lease`, never as a copy under a new name (`-on-main`, `-2`): landed means gone. Hand the commit or patch to the  
  integrator (Handoff), never push it onto main. Never touch  
  /Volumes/Worktrees/wap (cowtree's donor) or the Integrator's trees. At most 2 open worktrees per worker, the one  
  handed off and the one being built: hand off before opening another; waiting work is a plan on its card.  
- A branch starts from origin/main only, never from an unlanded branch: a card that needs an unlanded step waits in  
  Backlog until that step lands. Handed-off work waiting in In review never stops a worker from taking the next card; a refused landing  
  goes back to its worker or to whoever is free.  
- Every wap file has one owner, its expert (notes/agents/wap-owner.md "Owners"), who reviews every change to it;  
  outside wap/core and wap/kernel a change of about 10 lines lands at once and is reviewed afterwards.  
- Commit and push your branch's progress all the time, notes, handovers and WIP included: a box or session can  
  disappear. Before and after a task `git status` shows a clean tree, up to date with origin/main.  
- Deliverable source starts in its proper tracked folder: examples in the samples repository, libraries in lib/, compiler proofs in wap/proofs/, outcome tests in test/. Never develop these in data/ for later promotion. Temporary diagnostic source belongs in probes/. Respect the samples repository boundary and use its own cowtree when changing it.  
- Generated output (logs, dumps, builds) goes in your own worktree's data/. Logs that must outlive your session:  
  /Users/me/dev/angles/wap/data/logs/<role or card>/. Nothing goes under ~/Library: all data stays local in the repo.  
- Whoever meets the user's uncommitted edits integrates them at once: complete, run, commit as "(user)", push.  
- Absolute paths and `git -C <worktree>`; in zsh `${var}:path`. Files named `*_local*` are globally git-ignored.  
- A search whose answer you don't know where to find goes to the `repo-search` agent (Haiku), and every rename or  
  signature change starts with `call-sites`: their excerpts come back, the dumps stay out of your context. Grep  
  inline only for a target you already know.  
- Renames of wap words go through `wap rename [--at <place>] <word> <new> [<file|folder>]`, and `wap usage <word>`  
  lists the places as the compiler binds them; never sed or fastmod over wap source. Where the tool falls short (a  
  missed place, a wrong one, too slow, a missing option), tell wap-supervisor with the exact command: the tool gets  
  fixed, not worked around.  

## Testing  
- Tiers, cheapest first: test_hello.sh for every branch; the test_<area> files (test/test_<area>.wap,  
  test/wap/test_<area>.sh) of what a change touches, in the background, as the worker's feedback; the whole run.sh  
  (and --stage, the census ratchet) only by the integrator, or alone and niced after telling it.  
- Everything the cloud can run goes there. On the Mac a worker's tree runs one test at a time (run.sh); landing  
  trees keep every core. For more than a few areas, or the whole suite, push your branch as `land-cloud-<branch>`.  
  The push starts the routine "wap landing suite (cloud)", one run per branch, several at once. To run some areas  
  only, put a line `cloud-areas: <a> <b> …` in the tip's commit message. Read the report from  
  origin/cloud-results/<branch> (report.md, results.txt), then delete land-cloud-<branch>, cloud-results/<branch>  
  and cloud-claim/<branch> (the cloud run cannot delete its claim). A re-pushed land-cloud branch runs again  
  only when its tip's committer date is the newest: `git commit --amend --no-edit` before the force-push.  
  Speed and size (test_self,  
  census) stay on the Mac.  
- Speed is the instruction count test_self reports, one run per tree: it is the same on every run, so a verdict on a  
  speed change (regression, trade, fix) is read from it at once. No wall-clock timing runs, no repetitions; memory is  
  measured as peak RSS from the same run.  
- Tests that passed before and fail after your change: fix them or roll the change back. A core change may land with  
  some tests red when a card names the red lines and how they get adjusted (`reds: <card>` in the merge message).  
  test_hello and the seed stay green.  
- Wait only for the smoke build (test_hello, about half a minute). Census, test_self and area runs go in the  
  background while you keep implementing the next thing; a branch is taken up again only when one of them reports a  
  red.  
- Start from the clean baseline: don't rebuild or retest main before your change. Whoever pushes keeps main green (a  
  red main: fix it at once or revert your push).  
- One heavy job of yours at a time (a compiler build, a census, a whole run), through scripts/job-slot.sh. A compiler  
  built once for a state of wap/ is shared by every tree (/Volumes/Worktrees/Build/wap-store/wap1-<hash>/): never rebuild it "to be sure".  
- Kill only your own processes, by PID, never pkill/killall by pattern. Every run that might paint gets `--no-window`.  
- GitHub API quota is shared: never poll `todo list` or `gh` in a loop.  

## Cards  
- The board: https://github.com/users/pannous/projects/10 (todo finds it from this checkout). Mechanics: `todo --help`.  
- Work is tracked on the board only: no session keeps a task list.  
- A card's text is minimal: the title and the few lines a reader needs (what fails, where, the test line). Nothing  
  implicit, no history (taken, handed off, landed, areas run): when something changed, a tiny commit link only.  
- `todo pick` shows the next cards in board order; `todo take <card> <session>` (the session keeps its name; a fresh worker's  
  first card takes `--rename`, which renames the session after the card). Before taking, check nobody has a branch or worktree for it; a  
  Backlog/Later card is checked for relevance first (fixed, duplicate → archive). The column is the priority; roadmap  
  (topic) cards belong in Roadmaps, and a roadmap's priority is its sub-cards' columns (`todo move <roadmap> <column>  
  --all` moves them, so none stays unpicked in Later); the user's own cards (drafts, issues not "Added by <session> with `todo add`") stay where the user put them.  
- When idle, take the next card of your roadmap yourself (`todo pick --topic <roadmap>`, then `todo take`); the  
  Supervisor names your roadmap and may hand you an urgent card first.  
- Every branch has a card; a card moved to In progress names its branch (`todo note <card> "branch: <name>"`), which  
  the worker also takes from. A parked branch gets its handover as a card note.  
- The Supervisor's plan for a card is pre-approved: implement it without asking, except a change to wap/core or  
  wap/kernel, which needs the user's OK (Layers). An undoable idea of your own beyond it may be built too, in its own  
  commits on the branch.  
- Explore before the first edit of a card, a bug or a "why" question: spec, history, live work and evidence.  
- Every feature plan, the smallest core change and the Supervisor's OK of one included, starts with a grep of wiki/ for  
  the form and its other spellings; the plan quotes the lines found, and a plan against one of them goes to the user.  
- Quick cards first: those that touch no wap/ source (scripts, tests, notes, wiki). A change in wap/ needs a compiler  
  build: never quick.  
- A TODO in the code names an existing card: `# TODO (card <name>) <text>`; without one it stays a plain TODO.  
- No card for what the wiki or a test already says: the page or the red test is the to-do. An edge  
  case gets no card: wap's board has no Edge column.  
- A new card's title is one plain sentence the user understands without context (what goes wrong or is wanted); keys,  
  names and paths go in the body.  
- Unrelated problems: a `todo note` on the nearest card, or a test line that shows them. Tiny no-choice fixes (typo,  
  stale comment, wrong path) on the spot, own commit.  
<!-- - No focus on edge cases unless a program, sample or wiki example needs them (user, 2026-11-18). They never halt  
  progress: a lib fix that needs no rebuild, else a card in Later with the root cause, and you take the next card. -->  
- A card is closed only with a commit: `todo done <card> <commit>`. Never retire holding a card: done, or  
  `todo release <card> "done: …; left: …; branch: …"`.  
- A red main: first `todo list "In progress"`. A card there with an Agent is owned: wait, don't report it again. Report only a  
  red with no card.  

## Handoff  
No Ready column, no merge queue: the worker never lands, pushes to main or publishes its work. Finished work goes to  
warp-integrator as the local commit or branch plus a patch, handed off by `todo handoff <card> [<tip>]` (`todo landing`); the  
integrator applies and checks it on the user's Mac and pushes to main. The handoff sets the fields Branch and Tip and moves the card to In review, the  
integrator's queue; a refused landing goes back to In progress with the reason as a note and you as Agent (`todo refuse`).  
A handoff builds on main only: a branch carrying another card's unlanded work is refused (`todo handoff`); wait  
for it to land, or build a different card.  
A card that needs no Mac (no measure, no native or Mac-only build: scripts, tests, lib, cloud tooling) may go to a  
cloud worker, a cloud session the Supervisor starts. Its brief and its handoff are comments on the card's issue: branch,  
tip, measures, outcomes. The integrator lands its change as one commit authored by pannous, without the cloud session's  
trailers.  
A handoff names one integrator: wap-integrator for theory and simplify-plan big items, wap-integrator-2 for small  
ones; the other takes it only when passed on.  

## Done  
- A major feature ships with its wiki page updated and its test lines in the same task.  
- Landing checks, then the handoff: `wap format <file>` on the .wap files you wrote; merge origin/main into the branch  
  (a real merge, its message summing up the change); run the checks of its path on that merge; hand it off; then  
  `todo done <card> <commit>`.  
- The areas run in the cloud, not on the Mac: push that merge as `land-cloud-<branch>` and hand off once  
  origin/cloud-results/land-cloud-<branch> shows no newly failing line, naming that report in the handoff.  
- Paths, checked on that merge, phase by phase; what later tests find is fixed forward, never by rewriting a landed  
  phase:  
  - **express** (the default): a green test_hello.sh (the compiler builds from the seed and says Hello) and  
    scripts/compiler-growth.sh (the three-uses rule, Layers).  
  - **normal**: express plus the test_<area> files the change touches.  
  - **careful**, for a change that may break the compiler for everyone (reader, emitter, value layout, self build,  
    seed): normal plus test_self.sh. The census ratchet never holds a landing: it runs after the push as a report,  
    and a red becomes a test/reds.txt line or a fix-forward card.  
- Results the user can try get a try line (`/Users/me/dev/bin/wap <full path>`) to warp-interviewer.  
- After the push remove your worktree and branches (local and remote). Deleting merged or stale things needs no  
  confirmation, except files the user touched.  
