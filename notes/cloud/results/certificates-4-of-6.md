# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 4 of 6

By wean 3abd344 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1544 s lean 407 s; 0 failed. 2026-12-25 13:15:44.

```
wean 3abd344, wean.cwasm e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, certificates b4c54b8a549f80b6db2d155f43ffc72d8c4208f8c6019320b3fa3a7d3b379eaa:
Mathlib: 1910 modules, 110076 theorems, 0 without a record, 2500 s of checking
all: 1910 modules, 110076 theorems, 0 without a record, 2500 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 8f44119e841807e8585a786e21796f588acc7fa4f64129173d636f01035c0385:
Mathlib: 1910 modules, 110076 theorems, 0 without a record, 522 s of checking
all: 1910 modules, 110076 theorems, 0 without a record, 522 s of checking
0 differences between the checkers
certificates-4-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32154 constants in 1615 other modules, found in 5 s
done in 549 s
peak 1203 MB
certificates-4-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 34708 constants in 1687 other modules, found in 5 s
done in 557 s
peak 1236 MB
certificates-4-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32022 constants in 1612 other modules, found in 5 s
done in 441 s
peak 1166 MB
certificates-4-of-6-wean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 42301 constants in 2215 other modules, found in 6 s
done in 1098 s
peak 1907 MB
certificates-4-of-6-wean-survey.log:
peak 2060 MB
peak 2060 MB
certificates-4-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32154 constants in 1615 other modules, found in 2 s
done in 127 s
peak 1030 MB
certificates-4-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 34708 constants in 1687 other modules, found in 3 s
done in 124 s
peak 1065 MB
certificates-4-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32022 constants in 1612 other modules, found in 3 s
done in 109 s
peak 965 MB
certificates-4-of-6-lean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 42301 constants in 2215 other modules, found in 3 s
done in 230 s
peak 1812 MB
certificates-4-of-6-lean-survey.log:
peak 893 MB
peak 893 MB
packed: 10070724 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

`wean.cwasm` of this run has the sha256 e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, as parts 3 and 5 of the same commit had.

The part is whole: 1910 of 1910 modules, 110076 theorems, checked by wean and by Lean. No line `differs:`, no line `left out:`, no theorem without a record, no process that failed or was started again.

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext (104317 records), Quot.sound (97151) and Classical.choice (87209), with the same counts for both, and each name with one fingerprint only. Statement and axioms are the same for all 110076 theorems, compared by a script of its own beside the program's `compare`.

### Seconds

Checking, all processes together: wean 2500, Lean 522. One of wean's four processes took 1098 s and the others 441 to 557, so the machine was mostly idle for the last nine minutes of wean's run. The slowest five modules for wean:

| module | theorems | wean, seconds | Lean, seconds |
|---|---|---|---|
| Mathlib.AlgebraicGeometry.AffineTransitionLimit | 108 | 32.3 | 8.1 |
| Mathlib.AlgebraicGeometry.GammaSpecAdjunction | 97 | 26.6 | 6.9 |
| Mathlib.RingTheory.DedekindDomain.AdicValuation | 280 | 26.4 | 5.8 |
| Mathlib.Analysis.Normed.Module.Multilinear.Curry | 123 | 22.9 | 3.9 |
| Mathlib.AlgebraicGeometry.EllipticCurve.Affine.AddSubMap | 53 | 22.1 | 7.4 |

### The box

The same box as part 3, right after it: `nproc` 4, 16087 MB. The setup and its times are in the file of part 3 and were not repeated. Part 4 alone: 33.1 minutes (wean 25.7, Lean 6.8, the rest comparison and packing), 0.6 GB. `df -h .` at the end: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G. Every step worked as written.
