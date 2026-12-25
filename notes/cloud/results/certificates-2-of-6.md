# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 2 of 6

By wean 3abd344 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 664 s lean 213 s; 0 failed. 2026-12-25 13:04:05.

```
wean 3abd344, wean.cwasm e612696cc515846ce4ffdf415db2bf684fb7ab72b8c9f287febade73bd9b2f12, certificates b4c54b8a549f80b6db2d155f43ffc72d8c4208f8c6019320b3fa3a7d3b379eaa:
Mathlib: 891 modules, 60273 theorems, 0 without a record, 193 s of checking
Lean: 446 modules, 2073 theorems, 0 without a record, 18 s of checking
Aesop: 132 modules, 771 theorems, 0 without a record, 3 s of checking
Batteries: 192 modules, 5220 theorems, 0 without a record, 34 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 9 s of checking
ProofWidgets: 24 modules, 373 theorems, 0 without a record, 2 s of checking
ImportGraph: 31 modules, 212 theorems, 0 without a record, 0 s of checking
Plausible: 13 modules, 87 theorems, 0 without a record, 0 s of checking
Qq: 14 modules, 36 theorems, 0 without a record, 0 s of checking
Cli: 3 modules, 84 theorems, 0 without a record, 4 s of checking
LeanSearchClient: 4 modules, 19 theorems, 0 without a record, 0 s of checking
all: 1910 modules, 70703 theorems, 0 without a record, 268 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 8f44119e841807e8585a786e21796f588acc7fa4f64129173d636f01035c0385:
Mathlib: 891 modules, 60273 theorems, 0 without a record, 57 s of checking
Lean: 446 modules, 2073 theorems, 0 without a record, 5 s of checking
Aesop: 132 modules, 771 theorems, 0 without a record, 1 s of checking
Batteries: 192 modules, 5220 theorems, 0 without a record, 9 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 2 s of checking
ProofWidgets: 24 modules, 373 theorems, 0 without a record, 0 s of checking
ImportGraph: 31 modules, 212 theorems, 0 without a record, 0 s of checking
Plausible: 13 modules, 87 theorems, 0 without a record, 0 s of checking
Qq: 14 modules, 36 theorems, 0 without a record, 0 s of checking
Cli: 3 modules, 84 theorems, 0 without a record, 1 s of checking
LeanSearchClient: 4 modules, 19 theorems, 0 without a record, 0 s of checking
all: 1910 modules, 70703 theorems, 0 without a record, 78 s of checking
0 differences between the checkers
certificates-2-of-6-wean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 16835 constants in 774 other modules, found in 2 s
done in 40 s
peak 944 MB
certificates-2-of-6-wean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 13228 constants in 575 other modules, found in 2 s
done in 69 s
peak 876 MB
certificates-2-of-6-wean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 11870 constants in 632 other modules, found in 2 s
done in 83 s
peak 917 MB
certificates-2-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 16213 constants in 630 other modules, found in 4 s
done in 150 s
peak 921 MB
certificates-2-of-6-wean-survey.log:
peak 2059 MB
peak 2059 MB
certificates-2-of-6-lean-0.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 16835 constants in 774 other modules, found in 0 s
done in 14 s
peak 512 MB
certificates-2-of-6-lean-1.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 13228 constants in 575 other modules, found in 0 s
done in 23 s
peak 550 MB
certificates-2-of-6-lean-2.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 11870 constants in 632 other modules, found in 1 s
done in 28 s
peak 606 MB
certificates-2-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 16213 constants in 630 other modules, found in 2 s
done in 49 s
peak 683 MB
certificates-2-of-6-lean-survey.log:
peak 904 MB
peak 904 MB
packed: 6585480 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

The part is whole: 1910 of 1910 modules (891 of Mathlib, 446 of Lean, 160 of Lake, the rest of the packages), 70703 theorems, checked by wean and by Lean. No line `differs:`, no line `left out:`, no theorem without a record, no process that failed or was started again. It ran on the box of part 1, with the same program files.

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read, name and fingerprint of each axiom; statement and axioms of each of the 70703 theorems are the same by both checkers.

- 70412 records name none but propext, Quot.sound and Classical.choice.
- 291 name 71 others, all of them Lake's own: `Lake.DataType.module` (34 records), `Lake.OpaqueConfigTarget.def` (16), `Lake.DataType.package` (16), `Lake.DataType.lean_lib` (14) and so on. They are axioms: Lake's `family_def` writes `public axiom` (`lean/src/lake/Lake/Util/Family.lean`). The report of the run before counted 74, which is this number with the three above.
- The installed Lean was asked, with `Lake.All` imported: all 71 are axioms in its environment, none a theorem, and for all 291 theorems `collectAxioms` answers what the record names.

```lean
import Lake
#print axioms Lake.instDataKindBool._proof_1   -- Lean and the record: [propext, Lake.DataType.bool]
```

For the records with the three axioms alone, whether one names too little was not looked for.

### Seconds

Checking, all processes together: wean 268, Lean 79. The slowest for wean: Batteries.Data.List.Lemmas 6.2 (Lean 1.8), Cli.Basic 4.2 (1.7), Mathlib.Data.List.TakeDrop 3.0 (0.9), Mathlib.Data.Finset.Card 2.8 (1.0), Mathlib.Data.List.Basic 2.7.

### The box

The box of part 1, set up once (its report has the steps): `nproc` 4, 16087 MB, no swap.

| step | minutes | disk after it, MB used |
|---|---|---|
| before | | 28648 |
| survey by wean | 8.5 | |
| wean's four processes, the longest | 2.6 | |
| survey by Lean | 2.7 | |
| Lean's four processes, the longest | 0.8 | |
| part 2 in all, with comparing and packing | 14.9 | 29635 |

`df -h .` at the end: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G.

For planning: the survey is made anew for each part, though it goes over the same 11459 modules. It took 11 of the 15 minutes of this part, and 13 of the 21 of part 1 (9.8 by wean, 3.4 by Lean).

### What did not work as written

Nothing in this part; for the setup see part 1.
