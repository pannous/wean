# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 5 of 6

By wean 3abd344 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1274 s lean 386 s; 0 failed. 2026-12-24 23:16:35.

```
wean 3abd344, wean.cwasm e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, certificates b4c54b8a549f80b6db2d155f43ffc72d8c4208f8c6019320b3fa3a7d3b379eaa:
Mathlib: 1910 modules, 80917 theorems, 0 without a record, 2115 s of checking
all: 1910 modules, 80917 theorems, 0 without a record, 2115 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 8f44119e841807e8585a786e21796f588acc7fa4f64129173d636f01035c0385:
Mathlib: 1910 modules, 80917 theorems, 0 without a record, 575 s of checking
all: 1910 modules, 80917 theorems, 0 without a record, 575 s of checking
0 differences between the checkers
certificates-5-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 46224 constants in 2385 other modules, found in 5 s
done in 901 s
peak 3026 MB
certificates-5-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 37566 constants in 1969 other modules, found in 5 s
done in 499 s
peak 1249 MB
certificates-5-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 42004 constants in 2380 other modules, found in 4 s
done in 380 s
peak 3406 MB
certificates-5-of-6-wean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 33141 constants in 1797 other modules, found in 4 s
done in 526 s
peak 2271 MB
certificates-5-of-6-wean-survey.log:
peak 1998 MB
peak 1998 MB
certificates-5-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 46224 constants in 2385 other modules, found in 3 s
done in 236 s
peak 2537 MB
certificates-5-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 37566 constants in 1969 other modules, found in 2 s
done in 121 s
peak 1180 MB
certificates-5-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 42004 constants in 2380 other modules, found in 2 s
done in 104 s
peak 2608 MB
certificates-5-of-6-lean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 33141 constants in 1797 other modules, found in 2 s
done in 161 s
peak 1687 MB
certificates-5-of-6-lean-survey.log:
peak 874 MB
peak 874 MB
packed: 7510996 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

The part is whole: 1910 of 1910 modules, 80917 theorems, checked by wean and by Lean. No line `differs:`, no line `left out:`, no theorem without a record, no process that failed or was started again.

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext (75542 records), Quot.sound (68809) and Classical.choice (63785), with the same counts for both.

### The two modules that ran out of memory before

| module | theorems | wean, seconds | Lean, seconds |
|---|---|---|---|
| Mathlib.AlgebraicGeometry.ProjectiveSpectrum.Functor | 58 | 84.2 | 26.6 |
| Mathlib.CategoryTheory.Abelian.Indization | 4 | 63.6 | 25.0 |

wean checks both in the ordinary run. The largest of its four processes peaked at 3406 MB.

### Seconds

Checking, all processes together: wean 2115, Lean 575. The slowest three for wean are below `Mathlib.CategoryTheory.Sites.SheafCohomology`: MayerVietoris 150.4 (Lean 49.1), ExactSequences 132.1 (43.5), Basic 129.8 (39.8).

### The box

`nproc` 4, 16087 MB, no swap. cache.mathlib.org answers. About 50 minutes in all: Mathlib was fetched beside the build of wean, and the part began as soon as the test had passed `in the other order too`, so the rest of the test (165 s) ran beside the survey.

| step | minutes | disk after it, GB used |
|---|---|---|
| toolchain | 0.3 | |
| seed | 0.4 | |
| Lean, as tar.zst, its source, wasmtime | 1.2 | |
| Mathlib: clone, cache, packages (7.3 GB) | 1.5 | 23, with the build under way |
| `wasm.sh wean` | 14.5 | 27 |
| `wasm.sh lake` | 0.4 | 27 |
| `probes/certificates/test/run.sh` | 7.0 (4.2 to the line that has to hold) | |
| part 5: wean 21.2, Lean 6.4, with comparison and packing | 28.6 | 28 |

`df -h .` at the end: 28G used, 42G free; 8.9G were used at the start. `du -sh data/certificates/mathlib`: 7.3G.

### What did not work as written

- `zstd` was not on the box; `apt-get install zstd` gave it, after `apt-get update`.
- The seed's 404 for a Linux archive, as the note says.
- `probes/certificates/test/run.sh`: 64 ✓, 0 ✗.
