# kernel: Init Std Lean, part 4 of 4

Commit 192fcab, Linux x86_64, 589 of 589 files, 2026-12-24 11:59:23.

```
WORST: wean accepts, Lean does not: 0
alike: 1241369 declarations, 589 files
```

No declaration differs and no run of wean failed, so there is no reproducer to cut. Both checks before the part gave the expected answers: every line ✓, and `alike: 4854 declarations, 1 files`.

Box: 4 cores, 16 GB, 3 runners; the part 63 minutes, the setup and the checks 25. Every step worked as written; the seed's 404 for a Linux archive is the expected one.

The time is not the comparison's alone. `scripts/wasm.sh kernel` has no test whether the program is current, and `test/kernel/compare.sh` calls it once for each batch of 48 files. So the same kernel is translated and compiled again 13 times in this part, most of it on one core: in the sixth batch the new `kernel.cwasm` was there 3.6 minutes after the batch began (its export of the files included), of 5.3 minutes in all. In the setup, the first `wasm.sh kernel` also fetches the seed's three programs, compiles them and makes the backend anew, which takes most of the 25 minutes.
