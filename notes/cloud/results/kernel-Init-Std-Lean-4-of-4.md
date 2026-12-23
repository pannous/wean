# kernel: Init Std Lean, part 4 of 4

Commit 29532b1, Linux x86_64, 589 of 589 files, 2026-12-23 21:11:52.

```
WORST: wean accepts, Lean does not: 0
alike: 1241369 declarations, 589 files
```

The whole part was run three times, one after the other; the block above is the first run. The others:

| run | minutes | files | alike | `WORST` | other differences | failed runs of wean |
|---|---|---|---|---|---|---|
| 1 | 6.6 | 589 | 1241369 | 0 | 0 | 0 |
| 2 | 5.1 | 589 | 1241369 | 0 | 0 | 0 |
| 3 | 4.8 | 589 | 1241369 | 0 | 0 | 0 |

The rows of the three runs are the same byte for byte. No run of wean failed in 1767, so there is no message to report and no reproducer to cut.

Status 134, seen twice in one batch of the part's earlier run at e6d1fb7, did not come again at 29532b1, in `Lean.Meta.Sym.ReplaceS` and `Lean.Meta.Tactic.Cbv.Main` or elsewhere. The 1241369 alike are the 1234524 of that run and its 6845 missing verdicts. This agrees with the fix of 29532b1a1 but does not prove that it was the cause: at e6d1fb7 the abort was not repeated in 213 further runs either.

Runs 2 and 3 took Lean's verdicts as run 1 had kept them; wean judged every file anew in each.

Box: 4 cores, 16 GB, 3 runners; the three runs 17 minutes, the setup and the checks about 7. Every step worked as written; the seed's 404 for a Linux archive is the expected one.
