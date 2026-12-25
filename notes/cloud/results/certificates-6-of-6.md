# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 6 of 6

By wean 3abd344 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1082 s lean 324 s; 0 failed. 2026-12-25 12:53:01.

```
wean 3abd344, wean.cwasm e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, certificates b4c54b8a549f80b6db2d155f43ffc72d8c4208f8c6019320b3fa3a7d3b379eaa:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 1610 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 1610 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 8f44119e841807e8585a786e21796f588acc7fa4f64129173d636f01035c0385:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 343 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 343 s of checking
0 differences between the checkers
certificates-6-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 7 s
done in 382 s
peak 1252 MB
certificates-6-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 8 s
done in 486 s
peak 1406 MB
certificates-6-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 9 s
done in 627 s
peak 1501 MB
certificates-6-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 6 s
done in 273 s
peak 1524 MB
certificates-6-of-6-wean-survey.log:
peak 2060 MB
peak 2060 MB
certificates-6-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 2 s
done in 87 s
peak 1070 MB
certificates-6-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 3 s
done in 107 s
peak 1218 MB
certificates-6-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 3 s
done in 142 s
peak 1311 MB
certificates-6-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 2 s
done in 66 s
peak 1243 MB
certificates-6-of-6-lean-survey.log:
peak 920 MB
peak 920 MB
packed: 6791432 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

The `wean.cwasm` of this run has the sha256 that part 5 of the same commit had: e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12.

The part is whole: 1909 of 1909 modules, 66216 theorems, checked by wean and by Lean. No line `differs:`, no line `left out:`, no theorem without a record, no process that failed or was started again.

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext (61403 records), Quot.sound (55535) and Classical.choice (48680), with the same counts for both. The same count does find a theorem's name put among the axioms of a copied record.

Beyond the program's own comparison, statement and axioms of each theorem were compared by their fingerprints: wean's records, Lean's and wean's of the earlier run (c1a2233, branch `records/certificates-6-of-6`) are the same for all 66216.

### Seconds

Checking, all processes together: wean 1610, Lean 343. The slowest for wean:

| module | wean | Lean |
|---|---|---|
| Mathlib.Geometry.Manifold.VectorBundle.Riemannian | 19.5 | 4.4 |
| Mathlib.FieldTheory.LinearDisjoint | 16.6 | 3.0 |
| Mathlib.RingTheory.Bialgebra.MonoidAlgebra | 15.3 | 2.2 |

The largest process of wean was the survey, 2060 MB; of those that check, 1524 MB.

### The box

`nproc` 4, 16087 MB, no swap. cache.mathlib.org answers. About 60 minutes in all, of which 9 were lost by a command of the run that waited for nothing, not by a step of the note.

| step | minutes | disk after it, GB used |
|---|---|---|
| at the start | | 9.0 |
| toolchain | 0.2 | 10.5 |
| seed | 0.4 | 10.6 |
| Lean, as tar.zst (3.0 GB), its source (0.8 GB), wasmtime, side by side | 1.0 | |
| Mathlib: clone, cache, packages (7.3 GB), beside the build of wean | 1.9 | 22.4, with the build under way |
| `wasm.sh wean` | 18.0 | 27.0 |
| `wasm.sh lake` | 0.4 | 27.0 |
| `probes/certificates/test/run.sh` | 8.6 (5.1 to the line that has to hold) | |
| part 6: wean 18.0, Lean 5.4, with comparison and packing | 24.4 | 28 |

The part began as soon as the test had passed `in the other order too`; the rest of the test, 3.5 minutes, ran beside the part. `df -h .` at the end: 28G used, 42G free. `du -sh data/certificates/mathlib`: 7.3G.

### What did not work as written

- `zstd` was not on the box; `apt-get install zstd` gave it, after `apt-get update`.
- The seed's 404 for a Linux archive, as the note says.
- `probes/certificates/test/run.sh`: 64 ✓, 0 ✗.
