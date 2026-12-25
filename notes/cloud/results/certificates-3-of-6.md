# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 3 of 6

By wean 3abd344 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 908 s lean 288 s; 0 failed. 2026-12-25 12:42:09.

```
wean 3abd344, wean.cwasm e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, certificates b4c54b8a549f80b6db2d155f43ffc72d8c4208f8c6019320b3fa3a7d3b379eaa:
Mathlib: 1910 modules, 132116 theorems, 0 without a record, 1694 s of checking
all: 1910 modules, 132116 theorems, 0 without a record, 1694 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 8f44119e841807e8585a786e21796f588acc7fa4f64129173d636f01035c0385:
Mathlib: 1910 modules, 132116 theorems, 0 without a record, 437 s of checking
all: 1910 modules, 132116 theorems, 0 without a record, 437 s of checking
0 differences between the checkers
certificates-3-of-6-wean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 20460 constants in 842 other modules, found in 4 s
done in 334 s
peak 1058 MB
certificates-3-of-6-wean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 25161 constants in 1153 other modules, found in 6 s
done in 461 s
peak 1193 MB
certificates-3-of-6-wean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 29712 constants in 1278 other modules, found in 6 s
done in 519 s
peak 1291 MB
certificates-3-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 31916 constants in 1490 other modules, found in 6 s
done in 508 s
peak 1251 MB
certificates-3-of-6-wean-survey.log:
peak 2060 MB
peak 2060 MB
certificates-3-of-6-lean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 20460 constants in 842 other modules, found in 2 s
done in 98 s
peak 902 MB
certificates-3-of-6-lean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 25161 constants in 1153 other modules, found in 3 s
done in 127 s
peak 1050 MB
certificates-3-of-6-lean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 29712 constants in 1278 other modules, found in 2 s
done in 135 s
peak 1021 MB
certificates-3-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 31916 constants in 1490 other modules, found in 3 s
done in 134 s
peak 1057 MB
certificates-3-of-6-lean-survey.log:
peak 921 MB
peak 921 MB
packed: 12117196 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

`wean.cwasm` of this run has the sha256 e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, as part 5 of the same commit had.

The part is whole: 1910 of 1910 modules, 132116 theorems, checked by wean and by Lean. No line `differs:`, no line `left out:`, no theorem without a record, no process that failed or was started again.

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext (119234 records), Quot.sound (111894) and Classical.choice (89291), with the same counts for both, and each name with one fingerprint only. Statement and axioms are the same for all 132116 theorems, compared by a script of its own beside the program's `compare`.

### Seconds

Checking, all processes together: wean 1694, Lean 437. The slowest five:

| module | theorems | wean, seconds | Lean, seconds |
|---|---|---|---|
| Mathlib.Algebra.Category.Ring.Limits | 280 | 33.8 | 7.6 |
| Mathlib.Algebra.Category.CommBialgCat | 105 | 32.5 | 8.6 |
| Mathlib.Algebra.Category.CommHopfAlgCat | 93 | 31.6 | 8.1 |
| Mathlib.RingTheory.TensorProduct.Maps | 258 | 30.1 | 6.5 |
| Mathlib.Algebra.Category.ModuleCat.Sheaf.PushforwardContinuous | 72 | 19.2 | 5.0 |

### The box

`nproc` 4, 16087 MB. cache.mathlib.org answers. Steps on one line ran side by side.

| step | minutes | disk it took |
|---|---|---|
| toolchain | 0.2 | 1.5 GB |
| seed | 0.4 | 0.1 GB |
| Lean, as tar.zst (0.3); its source (1.1); wasmtime (0.1) | 1.1 | about 3.9 GB, all three |
| Mathlib: clone (0.2), cache and packages (1.8), beside the build of wean | 2.0 | 7.3 GB |
| `wasm.sh wean` | 17.0 | about 5 GB |
| `wasm.sh lake` | 0.4 | 0.1 GB |
| `test/backend/compare.sh` on 1018.lean and tests/pkg/homo, each `1 alike`; beside it `probes/certificates/test/run.sh` | 7.4 | 0.4 GB |
| part 3: wean 15.1, Lean 4.8, with building the program, comparison and packing | 21.2 | 0.7 GB |

`df -h .` at the end: 28G used, 42G free; 9.0G were used at the start. `du -sh data/certificates/mathlib`: 7.3G.

### What did not work as written

- `zstd` was not on the box; `apt-get install zstd` gave it.
- The seed's 404 for a Linux archive, as the note says.
- `probes/certificates/test/run.sh`: 64 ✓, 0 ✗.
