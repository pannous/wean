# kernel: Init Std Lean, part 2 of 4

Commit fc4c8a7, Linux x86_64, 589 of 589 files, 2026-12-24 11:55:39.

```
WORST: wean accepts, Lean does not: 0
alike: 1194874 declarations, 589 files
```

No reproducers: no declaration differs. The 589 rows are 589 different files, none with a count of 0, and no run of wean failed.

At e6d1fb7 one run of this part ended with status 134, in `Std.Data.Iterators.Lemmas.Consumers.Monadic.Set`, and 570 verdicts were missing. At fc4c8a7 that module is alike; the 1194874 are the 1194304 of that run and those 570. This was one run of the part, so it does not say that the abort can no longer come.

## The box

`nproc` 4, memory 16087 MB, `RUNNERS` 3; the part took 66 minutes, the setup and the checks 29.

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.

- `test/kernel/compare.sh` calls `scripts/wasm.sh kernel`, which writes and translates the kernel anew each time, though nothing changed: 4 to 5 minutes on one core. `test/part.sh` calls it for each of its 13 batches, so about an hour of the 66 minutes went there; the comparison of a batch takes about a minute or less. `wasm.sh current` knows whether `wean` and `lake` are up to date, but not the kernel.
- The first `scripts/wasm.sh kernel` took 22 minutes: the seed's three programs fetched and translated, 5; wean's modules elaborated, 5; the backend made by itself once, as the seed's is of other sources, 8; the kernel, 5. The note says 5 minutes for the setup.
- The 404 of `refresh-seed.sh --fetch` for a Linux archive came as the note says. All other steps worked as written.
