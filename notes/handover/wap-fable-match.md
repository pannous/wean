# wap-fable-match handover

- Worktree: /Volumes/Worktrees/words-as-enums
  - Branch s7-index-gamma at 963ab397a (landed as 23f15abd7; the remote branch is deleted).
  - The worktree is clean, with nothing to commit.
- Landed today:
  - s7-items-global as 1d37b8705 (#257: global constants);
  - s7-index-gamma as 23f15abd7 (#262: enum index typed under typing's Γ; the 6 proposition checks are green).

## Open: #257 follow-up, HELPERS / TYPED_HELPERS (the last 2 rejected sites, primitives.wap:137:68 and lists.wap:27:62)
- Probed on 9c7a3c511, tree data/otw7/sites/helpers with eprints:
  - `HELPERS[name]` postpones at its function's close. The map's item type is a letter answered only once its function values are typed, and that wait goes to s.late.
  - The rejecting read is a typing read (x.typing yes) of the enclosing call. The local is still pending_open, so `bound` passes, and headed_read → typed_read (fitted_into) returns ø.
- Guess, not probed: the pending local's type is the unanswered letter, while value_headed(n) is now (Emission) -> int, so equal() fails.
- Interrupted by the reboot: self5.log, the HEADED print in headed_read showing own/filled/wanted types.
  - Rerun: `bash data/otw7/self-probe.sh /Volumes/Worktrees/words-as-enums/data/otw7/sites/helpers /Volumes/Worktrees/words-as-enums/data/otw7/sites/helpers/self5.log`, then grep HEADED/REJECTED.
- Tried, no effect (rejected stays 2): an entry waits on a pending_open local when not typing, plus term_of not walking while s.waiting. That tree still carries the patch; drop it from a fix.
- Next: confirm the type mismatch, then the general fix: the pending local read at the answered letter (filled type), or postponed's local retyped when the letter is answered. The shape goes to the supervisor first.
- If the fix is big, the supervisor wants the plain rewrite described: a match over the name instead of the map of functions. The user decides.

## Waiting on others
- Nothing.
