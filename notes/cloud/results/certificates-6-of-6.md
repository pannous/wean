# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 6 of 6

By wean 192fcab and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1007 s lean 326 s; 0 failed. 2026-12-24 11:48:48.

```
wean 192fcab, wean.cwasm 780b961cc11c988b53c786982f68f1044a13e9f8e7e134037ba97c3fa2397583, certificates e35cf8ae4bd44d72a072c5eb8f2324c9acce4099671488494cb8642bcf7b67ed:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 1440 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 1440 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates 5869b92e611530b81750ba177db7e96fcf038b667eb7a41bda55735b773dd0c6:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 342 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 342 s of checking
0 differences between the checkers
certificates-6-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 5 s
done in 332 s
peak 1189 MB
certificates-6-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 6 s
done in 434 s
peak 1343 MB
certificates-6-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 7 s
done in 563 s
peak 1437 MB
certificates-6-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 5 s
done in 251 s
peak 1460 MB
certificates-6-of-6-wean-survey.log:
peak 2031 MB
peak 2031 MB
certificates-6-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 2 s
done in 85 s
peak 1080 MB
certificates-6-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 3 s
done in 104 s
peak 1228 MB
certificates-6-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 3 s
done in 141 s
peak 1325 MB
certificates-6-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 1 s
done in 66 s
peak 1255 MB
certificates-6-of-6-lean-survey.log:
peak 1027 MB
peak 1027 MB
packed: 6792724 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand

66216 theorems of 1909 modules of Mathlib, 0 without a record, 0 differences, no process failed. wean 1007 s, Lean 326 s, with 4 processes; the survey is 438 s and 184 s of them.

### 49 theorems have a record that names a theorem as an axiom, by both checkers alike

It is the fault described in the results of 1/1 of the same day (`getModify.eq_1`): a lemma that several modules declare is laid from the public file of another module, where it is an axiom, and the module's own proof is checked under another name. Which records are hit depends on how the modules are dealt. Ten lemmas are named so:

| lemma named as an axiom | theorems |
|---|---|
| ContinuousLinearMap.mk.congr_simp | 20 |
| toContinuousMap.congr_simp | 15 |
| Homeomorph.setCongr.eq_1 | 8 |
| OpenPartialHomeomorph.mk.congr_simp | 7 |
| TopologicalSpace.Clopens.mk.congr_simp | 7 |
| TopCat.Presheaf.restrictOpen.congr_simp | 2 |
| AddEquiv.mk.congr_simp | 2 |
| Set.image2.eq_1, Multiset.pmap.congr_simp, Subring.copy.congr_simp | 1 each |

```lean
import Mathlib.Data.PNat.Factors
#print axioms PNat.factorMultiset_one     -- Lean: [propext, Classical.choice, Quot.sound]; the record names Multiset.pmap.congr_simp too
#print axioms Multiset.pmap.congr_simp    -- Lean: [propext, Quot.sound]
```

Only lemmas that have a record in this part are counted, so there may be more. Besides these the records name propext, Quot.sound and Classical.choice alone. Whether a record names too little was not looked for.

### Memory, in MB

Resident is what the log says; addresses is the size of the WebAssembly memory, which never shrinks, read from `/proc/<pid>/maps` once a second. Lean's own program is native and has none.

| process | wean, resident | wean, addresses of 4096 | Lean, resident |
|---|---|---|---|
| survey | 2031 | 1797 | 1027 |
| part 21/24 | 1189 | 1005 | 1080 |
| part 22/24 | 1343 | 1287 | 1228 |
| part 23/24 | 1437 | 1373 | 1325 |
| part 24/24 | 1460 | 1333 | 1255 |

The highest use of the addresses is the survey's first step, `modules`, which reads the public file of all 11459 modules and gives none back; every step after it that was measured stays at 730 or less. The first steps were over before the measuring worked, so the first four were run again in a folder of their own: 1797, 649, 609, 578, with 1992 resident for the first. At least 10 GB of the box's memory were free all the time.

### The box

`nproc` 4, 16087 MB, 4 processes. cache.mathlib.org answers. Setup and checks 26 minutes (steps in the results of 1/1; `test/backend/packages.sh` is not needed with Mathlib), this part 24. The other parts can be planned with 50 minutes and 23 GB beyond the bare box, or less if one box does several: fetching and surveys are then done once.

| step | seconds | disk after it, MB used |
|---|---|---|
| before | | 21684 |
| clone and `lake exe cache get`, 8908 files, and lake build of the packages | about 70 | 29466 |
| survey by wean, 13 files | 438 | |
| four parts by wean, the longest | 569 | |
| survey by Lean | 184 | |
| four parts by Lean, the longest | 142 | |
| compare and pack | about 23 | 30005 |

`df -h .`: 30G used, 40G free. `du -sh data/certificates/mathlib`: 7.3G.

### What did not work as written

`library.sh` without Mathlib makes an empty `data/certificates/mathlib`. A run with Mathlib after it takes the folder for the clone, and from reading the script would stop with "is no longer". The empty folder was removed by hand between the two runs.
