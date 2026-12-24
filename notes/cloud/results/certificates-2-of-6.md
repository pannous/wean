# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 2 of 6

By wean c1a2233 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 106 s lean 42 s; 0 failed. 2026-12-24 18:22:31.

```
wean c1a2233, wean.cwasm 18b99244d9a11ad98cf0b6e975fcf041edf503a8e3bac2f65b95742b788dc014, certificates a73c6555ccac6a61606fbc6be6d961774979526459bf4b692fd134bff3b77212:
Mathlib: 891 modules, 60273 theorems, 0 without a record, 119 s of checking
Lean: 446 modules, 2073 theorems, 0 without a record, 11 s of checking
Aesop: 132 modules, 771 theorems, 0 without a record, 2 s of checking
Batteries: 192 modules, 5220 theorems, 0 without a record, 19 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 5 s of checking
ProofWidgets: 24 modules, 373 theorems, 0 without a record, 1 s of checking
ImportGraph: 31 modules, 212 theorems, 0 without a record, 0 s of checking
Plausible: 13 modules, 87 theorems, 0 without a record, 0 s of checking
Qq: 14 modules, 36 theorems, 0 without a record, 0 s of checking
Cli: 3 modules, 84 theorems, 0 without a record, 2 s of checking
LeanSearchClient: 4 modules, 19 theorems, 0 without a record, 0 s of checking
all: 1910 modules, 70703 theorems, 0 without a record, 163 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates bf12d11e1d716a414c0073a37ed4bd67addbba3cb265cba38a2b4a906165d7c1:
Mathlib: 891 modules, 60273 theorems, 0 without a record, 44 s of checking
Lean: 446 modules, 2073 theorems, 0 without a record, 4 s of checking
Aesop: 132 modules, 771 theorems, 0 without a record, 0 s of checking
Batteries: 192 modules, 5220 theorems, 0 without a record, 7 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 1 s of checking
ProofWidgets: 24 modules, 373 theorems, 0 without a record, 0 s of checking
ImportGraph: 31 modules, 212 theorems, 0 without a record, 0 s of checking
Plausible: 13 modules, 87 theorems, 0 without a record, 0 s of checking
Qq: 14 modules, 36 theorems, 0 without a record, 0 s of checking
Cli: 3 modules, 84 theorems, 0 without a record, 1 s of checking
LeanSearchClient: 4 modules, 19 theorems, 0 without a record, 0 s of checking
all: 1910 modules, 70703 theorems, 0 without a record, 60 s of checking
0 differences between the checkers
certificates-2-of-6-wean-0.log:
11463 modules, 478 of 11459 to check, surveyed in 0 s
they reach 16835 constants in 774 other modules, found in 2 s
done in 27 s
peak 944 MB
certificates-2-of-6-wean-1.log:
11463 modules, 477 of 11459 to check, surveyed in 0 s
they reach 13228 constants in 575 other modules, found in 2 s
done in 44 s
peak 876 MB
certificates-2-of-6-wean-2.log:
11463 modules, 478 of 11459 to check, surveyed in 0 s
they reach 11870 constants in 632 other modules, found in 2 s
done in 54 s
peak 917 MB
certificates-2-of-6-wean-3.log:
11463 modules, 477 of 11459 to check, surveyed in 0 s
they reach 16213 constants in 630 other modules, found in 3 s
done in 97 s
peak 922 MB
certificates-2-of-6-wean-survey.log:
peak 561 MB
peak 561 MB
certificates-2-of-6-lean-0.log:
11463 modules, 478 of 11459 to check, surveyed in 0 s
they reach 16835 constants in 774 other modules, found in 0 s
done in 10 s
peak 510 MB
certificates-2-of-6-lean-1.log:
11463 modules, 477 of 11459 to check, surveyed in 0 s
they reach 13228 constants in 575 other modules, found in 0 s
done in 18 s
peak 549 MB
certificates-2-of-6-lean-2.log:
11463 modules, 478 of 11459 to check, surveyed in 0 s
they reach 11870 constants in 632 other modules, found in 0 s
done in 21 s
peak 598 MB
certificates-2-of-6-lean-3.log:
11463 modules, 477 of 11459 to check, surveyed in 0 s
they reach 16213 constants in 630 other modules, found in 1 s
done in 39 s
peak 675 MB
certificates-2-of-6-lean-survey.log:
peak 258 MB
peak 258 MB
packed: 6584296 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

70703 theorems of 1910 modules (891 of Mathlib, 446 of Lean, 160 of Lake, the rest of the packages), 0 without a record, 0 lines `differs:`, no process failed. The program is that of commit c1a2233, as in part 1.

### No record names a theorem as an axiom

0 of the 70703 records of wean and 0 of the 70703 of Lean. Every record was read.

- 70412 name none but `propext`, `Quot.sound` and `Classical.choice`.
- 291, the same for both checkers, name others too, 74 names in all, each of Lake's own: `Lake.DataType.module` (34 records), `Lake.OpaqueConfigTarget.def` (16), `Lake.DataType.package` (16), `Lake.DataType.lean_lib` (14) and so on. They are axioms: Lake's source declares them so (`public axiom` in `lean/src/lake/Lake/Config/ConfigTarget.lean`, and what its `data_type` and facet commands write, `Lake/Util/Family.lean`).
- Lean was asked, with Mathlib and `Lake.All` imported: all 74 are axioms in its environment, none a theorem, and for all 291 theorems what `collectAxioms` answers is just what the record names.

```lean
import Lake.All
#print axioms Lake.instDataKindUnit._proof_1   -- Lean and the record: [propext, Lake.DataType.unit]
```

For the records with the three axioms alone, whether one names too little was not looked for.

### The box

The box of part 1, set up once. `nproc` 4, 16087 MB, 4 processes.

| step | seconds | disk after it, MB used |
|---|---|---|
| before | | 28759 |
| this part: wean 106, Lean 42, the rest comparing and packing | 163 | 29247 |

The longest of the four processes took 97 s by wean and 39 s by Lean. `df -h .`: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G. The records take 50 MB for each checker.

The seconds hold no survey: `data/certificates/certificates-1-of-6/{wean,lean}.survey` was copied to this part's folder before it started, as one survey serves all parts on a machine (`notes/certificates-library.md`). The program compared it with the checker's files and the modules and took it. A box that does another part alone adds the survey of part 1: about 6 minutes for wean and 2 for Lean.

### What did not work as written

`library.sh` keeps the survey in the part's own folder, so a second part on the same box makes it again unless it is copied by hand.
