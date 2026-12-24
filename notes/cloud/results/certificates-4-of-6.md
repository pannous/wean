# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 4 of 6

By wean c1a2233 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1332 s lean 481 s; 0 failed. 2026-12-24 19:09:40.

```
wean c1a2233, wean.cwasm 18b99244d9a11ad98cf0b6e975fcf041edf503a8e3bac2f65b95742b788dc014, certificates a73c6555ccac6a61606fbc6be6d961774979526459bf4b692fd134bff3b77212:
Mathlib: 1910 modules, 110076 theorems, 0 without a record, 1829 s of checking
all: 1910 modules, 110076 theorems, 0 without a record, 1829 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates bf12d11e1d716a414c0073a37ed4bd67addbba3cb265cba38a2b4a906165d7c1:
Mathlib: 1910 modules, 110076 theorems, 0 without a record, 601 s of checking
all: 1910 modules, 110076 theorems, 0 without a record, 601 s of checking
0 differences between the checkers
certificates-4-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32154 constants in 1615 other modules, found in 6 s
done in 402 s
peak 1169 MB
certificates-4-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 34708 constants in 1687 other modules, found in 6 s
done in 400 s
peak 1202 MB
certificates-4-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32022 constants in 1612 other modules, found in 5 s
done in 333 s
peak 1132 MB
certificates-4-of-6-wean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 42301 constants in 2215 other modules, found in 8 s
done in 849 s
peak 2065 MB
certificates-4-of-6-wean-survey.log:
peak 2060 MB
peak 2060 MB
certificates-4-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32154 constants in 1615 other modules, found in 3 s
done in 142 s
peak 1029 MB
certificates-4-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 34708 constants in 1687 other modules, found in 3 s
done in 143 s
peak 1063 MB
certificates-4-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 32022 constants in 1612 other modules, found in 3 s
done in 130 s
peak 965 MB
certificates-4-of-6-lean-3.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 42301 constants in 2215 other modules, found in 4 s
done in 260 s
peak 1811 MB
certificates-4-of-6-lean-survey.log:
peak 894 MB
peak 894 MB
packed: 10070340 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

Commit c1a2233, by the same program files as part 3. 110076 theorems of 1910 modules of Mathlib, 0 without a record, 0 refused, 0 lines `differs:`, no process failed. wean 1332 s, Lean 481 s, with 4 processes; the survey is 475 s and 219 s of them.

### No record names a theorem as an axiom

All records of both checkers were read: **0 of 110076 name an axiom other than propext, Quot.sound and Classical.choice**, so none names a theorem. By both alike, propext stands in 104317 records, Quot.sound in 97151, Classical.choice in 87209.

Too few axioms was looked for in a sample: for 289 theorems, one each from random modules, Lean's `#print axioms` after `import Mathlib` answers just what the record says; 0 differ.

### One process takes twice as long

Process 3 took 849 s by wean and 2065 MB, the other three 333 to 402 s and 1202 MB at most. By Lean it is 260 s against 130 to 143 s, and 1811 MB against 1063, so it is the work dealt to it, not wean. No single module makes it: the slowest by wean are

| module | theorems | wean | Lean |
|---|---|---|---|
| Mathlib.AlgebraicGeometry.AffineTransitionLimit | 108 | 23.1 s | 7.6 s |
| Mathlib.RingTheory.DedekindDomain.AdicValuation | 280 | 21.1 s | 6.6 s |
| Mathlib.AlgebraicGeometry.GammaSpecAdjunction | 97 | 19.1 s | 11.3 s |

### The box

The box of part 3, with its setup, its checks (one ✗ below the line, `it keeps its proof`) and its Mathlib: see the results of 3/6. `nproc` 4, 16087 MB.

| step | seconds | disk |
|---|---|---|
| survey by wean | 475 | |
| four parts by wean, the longest | 857 | |
| survey by Lean | 219 | |
| four parts by Lean, the longest | 262 | |
| the whole of `part.sh`, with compare and pack | 1849 | 547 MB of records, 10 MB packed |

`df -h .`: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G. This part 31 minutes; a second part on the same box costs only this. Every step worked as written.
