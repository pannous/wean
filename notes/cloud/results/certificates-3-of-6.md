# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 3 of 6

By wean c1a2233 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1028 s lean 312 s; 0 failed. 2026-12-24 18:37:48.

```
wean c1a2233, wean.cwasm 18b99244d9a11ad98cf0b6e975fcf041edf503a8e3bac2f65b95742b788dc014, certificates a73c6555ccac6a61606fbc6be6d961774979526459bf4b692fd134bff3b77212:
Mathlib: 1910 modules, 132116 theorems, 0 without a record, 1833 s of checking
all: 1910 modules, 132116 theorems, 0 without a record, 1833 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates bf12d11e1d716a414c0073a37ed4bd67addbba3cb265cba38a2b4a906165d7c1:
Mathlib: 1910 modules, 132116 theorems, 0 without a record, 435 s of checking
all: 1910 modules, 132116 theorems, 0 without a record, 435 s of checking
0 differences between the checkers
certificates-3-of-6-wean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 20460 constants in 842 other modules, found in 5 s
done in 373 s
peak 1058 MB
certificates-3-of-6-wean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 25161 constants in 1153 other modules, found in 6 s
done in 506 s
peak 1193 MB
certificates-3-of-6-wean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 29712 constants in 1278 other modules, found in 6 s
done in 570 s
peak 1291 MB
certificates-3-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 31916 constants in 1490 other modules, found in 7 s
done in 548 s
peak 1251 MB
certificates-3-of-6-wean-survey.log:
peak 2060 MB
peak 2060 MB
certificates-3-of-6-lean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 20460 constants in 842 other modules, found in 2 s
done in 98 s
peak 903 MB
certificates-3-of-6-lean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 25161 constants in 1153 other modules, found in 3 s
done in 130 s
peak 1049 MB
certificates-3-of-6-lean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 29712 constants in 1278 other modules, found in 3 s
done in 134 s
peak 1022 MB
certificates-3-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 31916 constants in 1490 other modules, found in 3 s
done in 132 s
peak 1056 MB
certificates-3-of-6-lean-survey.log:
peak 921 MB
peak 921 MB
packed: 12117136 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

Commit c1a2233. 132116 theorems of 1910 modules of Mathlib, 0 without a record, 0 refused, 0 lines `differs:`, no process failed. wean 1028 s, Lean 312 s, with 4 processes; the survey is 454 s and 170 s of them.

### No record names a theorem as an axiom

All records of both checkers were read: **0 of 132116 name an axiom other than propext, Quot.sound and Classical.choice**, so none names a theorem. By both alike, propext stands in 119234 records, Quot.sound in 111894, Classical.choice in 89291. The same count over the records of part 6 made by wean 192fcab finds the 49 records and ten lemmas its results name.

Too few axioms was looked for in a sample: for 287 theorems, one each from random modules, Lean's `#print axioms` after `import Mathlib` answers just what the record says; 0 differ.

### The checks before it

The commands of section 2 answer as expected: `2`, `1 alike` for 1018.lean and for homo. `probes/certificates/test/run.sh`: every line up to `in the other order too` ✓. One ✗ below it, all other lines ✓:

```
✗ it keeps its proof
0 of 4 proofs are certificates now
2 stay because the kernel may compute with them, 2 because they have no certificate that rests on Lean's axioms alone
```

The check looks for the text `1 because they have no certificate`; the program says 2, and says it in other words.

### The box

`nproc` 4, 16087 MB, 4 processes. cache.mathlib.org answers (404 of the server itself for `/`). `zstd` was there. Largest process: wean's survey, 2060 MB; its parts 1291 at most, Lean's 1056.

| step | seconds | MB of disk it added |
|---|---|---|
| wap's toolchain | 15 | 1522 |
| seed | 28 | 72 |
| Lean | 17 | 2970 |
| Lean's source | 55 | 907 |
| wasmtime | 2 | 120 |
| `wasm.sh wean` | 1167 | about 5000 (12748 measured, with Mathlib fetched at the same time) |
| 1018.lean and `#eval` | 1 | 0 |
| `wasm.sh lake` | 26 | 38 |
| homo | 4 | 21 |
| `run.sh` | 540 | |
| Mathlib: clone 8, cache and packages 100 | 108 | 7.3 GB |
| this part: survey by wean | 454 | |
| four parts by wean, the longest | about 575 | |
| survey by Lean | 170 | |
| four parts by Lean, the longest | about 136 | |
| the whole of `part.sh`, with programs, compare and pack | 1419 | 573 MB of records, 12 MB packed |

`df -h .`: 28G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G. Setup and checks 31 minutes, this part 24.

### Not as written

Mathlib was fetched while wean was built, by the same commands as in `library.sh`, which then took what was there. Nothing else.
