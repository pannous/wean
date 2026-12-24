# kernel: Init Std Lean, part 3 of 4

Commit fc4c8a7, Linux x86_64, 589 of 589 files, 2026-12-24 11:25:48.

```
WORST: wean accepts, Lean does not: 0
alike: 1220715 declarations, 589 files
```

No case of `WORST` and no other difference, so there is nothing to reduce.

Box: 4 cores, 16 GB, 3 runners; this part 44 minutes, the setup 2, the checks of section 2 about 21, of which 17 are the first build of the kernel (`scripts/wasm.sh kernel`, started by hand beside `test_compare.sh`). Every step worked as written; the seed's 404 for Linux is the expected one.

`scripts/wasm.sh kernel` translates and compiles the kernel again each time, though nothing changed, and `test/kernel/compare.sh` calls it once per batch: the last batch, of 13 modules, still took 2.6 minutes, a batch of 48 between 2.9 and 3.9. So most of the 44 minutes, some 30 over the 13 batches, went into the same kernel made anew; the previous run of this part (e6d1fb7) took 10 minutes in all.
