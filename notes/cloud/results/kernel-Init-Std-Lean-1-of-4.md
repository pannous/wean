# kernel: Init Std Lean, part 1 of 4

Commit fc4c8a7, Linux x86_64, 589 of 589 files, 2026-12-24 11:25:14.

```
WORST: wean accepts, Lean does not: 0
alike: 1151971 declarations, 589 files
```

No reproducers: no declaration differs. The 589 rows are 589 different files, none with a count of 0, and no run of wean failed. The count is that of the part's run at e6d1fb7.

## The box

`nproc` 4, memory 16087 MB, `RUNNERS` 3; the part took 47 minutes, the setup and the checks 18.

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.

- About 36 of the 47 minutes went into making the same kernel again. `test/part.sh` calls `test/kernel/compare.sh` for each of its 13 batches, that calls `scripts/wasm.sh kernel`, and `translate` there writes and compiles `data/lean/programs/kernel` whether or not a source changed. One such call with nothing changed took 2 min 44 s: about 1 min 40 s in `backend.cwasm`, on one core, and 1 min in `host compile`, on four. The 36 minutes are 13 times that call, not measured in the part itself; its last batch, of only 13 files, took 3 minutes. `wasm.sh current` answers for `wean` and `lake` only, not for `kernel`.
- wean against Lean's oracle on four single files, one run each: 4.1 s against 2.4 s (`Lean.Elab.Tactic.SimpTrace`), 5.9 against 2.7 (`…Split`), 3.0 against 1.7 (`…Unfold`), 2.2 against 0.7 (`Lean.Elab.Time`).
- The 404 of `refresh-seed.sh --fetch` for a Linux archive came as the note says. Every step of sections 1 to 3 worked as written. The push of section 4 was made without `-f`: the branch's commit of the day before is an ancestor of this one.
