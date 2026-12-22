# kernel: Std Lean, part 1 of 12

Commit e940a5f, Linux x86_64, 143 of 143 files, 2026-12-22 11:36:30.

```
WORST: wean accepts, Lean does not: 0
alike: 383247 declarations, 143 files
```

No reproducers: no declaration differs.

## The box

`nproc` 4, memory 15 GB, `RUNNERS` 3; the part took 40 minutes, the first of six on this box (parts 1 to 6).

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.

- `test_compare.sh` and the export of `Init.Data.List.Basic` must not run at the same time on a fresh box: both clone and build the oracle, and the first try of `test_compare.sh` failed with `compare: the oracle does not build`. Run after it, every line was ✓.
- A part of Std and Lean takes far longer than the 3 minutes the note gives for one of Init.
- The 404 of `refresh-seed.sh --fetch` for a Linux archive came as the note says. All other steps worked as written.
