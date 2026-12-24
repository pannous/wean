# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 5 of 6  

By wean c1a2233 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 76 s lean 3 s; 3 failed. 2026-12-24 18:54:40.  

```
wean c1a2233, wean.cwasm 18b99244d9a11ad98cf0b6e975fcf041edf503a8e3bac2f65b95742b788dc014, certificates a73c6555ccac6a61606fbc6be6d961774979526459bf4b692fd134bff3b77212:
Mathlib: 1908 modules, 80855 theorems, 0 without a record, 2954 s of checking
all: 1908 modules, 80855 theorems, 0 without a record, 2954 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates bf12d11e1d716a414c0073a37ed4bd67addbba3cb265cba38a2b4a906165d7c1:
Mathlib: 1910 modules, 80917 theorems, 0 without a record, 775 s of checking
all: 1910 modules, 80917 theorems, 0 without a record, 775 s of checking
2 differences between the checkers
differs: Mathlib.AlgebraicGeometry.ProjectiveSpectrum.Functor was not checked by [wean c1a2233]
differs: Mathlib.CategoryTheory.Abelian.Indization was not checked by [wean c1a2233]
certificates-5-of-6-wean-0.log:
11459 modules, 1 of 11459 to check, surveyed in 0 s
they reach 4163 constants in 295 other modules, found in 1 s

peak 2270 MB
certificates-5-of-6-wean-1.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 560 MB
certificates-5-of-6-wean-2.log:
11459 modules, 1 of 11459 to check, surveyed in 0 s
they reach 2507 constants in 143 other modules, found in 0 s

peak 2201 MB
certificates-5-of-6-wean-3.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 560 MB
certificates-5-of-6-wean-survey.log:
peak 559 MB
peak 559 MB
certificates-5-of-6-lean-0.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 260 MB
certificates-5-of-6-lean-1.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 259 MB
certificates-5-of-6-lean-2.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 261 MB
certificates-5-of-6-lean-3.log:
11459 modules, 0 of 11459 to check, surveyed in 0 s
they reach 0 constants in 0 other modules, found in 0 s
done in 0 s
peak 261 MB
certificates-5-of-6-lean-survey.log:
peak 240 MB
peak 240 MB
packed: 7508896 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand  

The part is not whole: wean has no records of 2 of 1910 modules (62 of 80917 theorems), as its memory does not suffice for them. Of the 80855 theorems that both checked, 0 differ and 0 are without a record.  

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext, Quot.sound and Classical.choice. The same count, over the records of part 6 made by 192fcab, finds the ten lemmas of that report, so it does see the fault.  

### Two modules exceed 4 GB of WebAssembly memory  

`Mathlib.AlgebraicGeometry.ProjectiveSpectrum.Functor` (58 theorems) and `Mathlib.CategoryTheory.Abelian.Indization` (4 theorems) end the process that checks them: `wasm trap: unreachable`, in `Runtime.extend`, called by `Kernel.apply` or for a wider `Kernel.Table`, below `Kernel.filled` and `Kernel.isSameCore`. It happens in the full run, with each module alone in a process, and with single proofs. Lean's own checker accepts them in 40 s and 35 s. It is no wrong verdict: nothing was recorded.  

```lean
import Mathlib.CategoryTheory.Abelian.Indization
open Lean
run_cmd Elab.Command.liftCoreM do
  let .thmInfo t ← getConstInfo `CategoryTheory.instIsIsoIndCoimageImageComparison | throwError "no theorem"
  addDecl (.thmDecl { t with name := `again })
```

| proof added again so | Lean's `lean`, with the import | wean's `lean` |  
|---|---|---|  
| CategoryTheory.instIsIsoIndCoimageImageComparison | accepted, 31 s | out of memory after 48 s |  
| AlgebraicGeometry.Proj.awayι_comp_map (import Mathlib.AlgebraicGeometry.ProjectiveSpectrum.Functor) | accepted, 24 s | out of memory after 29 s |  
| AlgebraicGeometry.Proj.sheafedSpaceMap._proof_1 | accepted, 10 s | out of memory after 27 s |  
| AlgebraicGeometry.Proj.localRingHom_comp_stalkIso, for comparison | accepted, 4 s | accepted, 14 s |  

wean's `lean` holds the imports in the same memory, so there a proof has less room than in the checker. Of the other proofs of the two modules, three more were tried with wean and accepted, the rest were not tried.  

### How this part was made: three runs  

The block above is of the last run, so its seconds are not those of the part.  

1. `library.sh 5/6`: wean 1211 s, Lean 487 s, 1329 modules by wean. A process ends at such a module, and what stood behind it in its share, 579 modules, was left out. Started again it would stop at the same place.  
2. By hand, those 579 modules with the same program, checker name, folder and survey, named by `--of`, in four processes: 403 s, all done. `--of` takes beginnings of names, so four modules of another part were checked too (below `Mathlib.CategoryTheory.Limits.Shapes.BinaryProducts`); their records were taken out again.  
3. `library.sh 5/6` again: it tries the two modules once more, compares and packs, 106 s. "3 failed" are the two processes and the comparison, which says 2 differences.  

| process of run 1 | wean, seconds | wean, peak MB | Lean, seconds | Lean, peak MB |  
|---|---|---|---|---|  
| survey | about 430 | 2060 | about 160 | 874 |  
| 17/24 | stopped after 91 modules | 2999 | 326 | 2536 |  
| 18/24 | 779 | 1313 | 162 | 1180 |  
| 19/24 | stopped after 282 modules | 2897 | 139 | 2608 |  
| 20/24 | 730 | 2493 | 215 | 1687 |  

Seconds of checking, all processes together: wean 2954 (without the two modules), Lean 775. The slowest for wean are three modules below `Mathlib.CategoryTheory.Sites.SheafCohomology`: `Basic` 202 s, `MayerVietoris` 200 s, `ExactSequences` 176 s, by Lean 58 s, 69 s and 62 s.  

### The box  

`nproc` 4, 16087 MB, no swap. cache.mathlib.org answers. Mathlib was fetched beside the build of wean, by the same commands as in `library.sh`.  

| step | seconds | disk after it, MB used |  
|---|---|---|  
| toolchain | 14 | |  
| seed | 27 | 10706 |  
| Lean, as zip, and its source | 89 | 14665 |  
| wasmtime | 2 | 14765 |  
| Mathlib: clone, cache, packages | 123 | 22913 |  
| `wasm.sh wean` | 1080 | 27651 |  
| `wasm.sh lake` | 24 | 27688 |  
| `probes/certificates/test/run.sh` | 478 | 28039 |  
| part 5, run 1 | 1758 | 28689 |  
| part 5, runs 2 and 3 | 509 | 28850 |  

`df -h .` after run 1: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G.  

### What did not work as written  

- `probes/certificates/test/run.sh`: 63 ✓, 1 ✗, below the line that has to hold: `it keeps its proof`. It says "0 of 4 proofs are certificates now; 2 stay because the kernel may compute with them, 2 because they have no certificate that rests on Lean's axioms alone", where the test expects "1 because they have no certificate".  
- `zstd` is not on the box and apt has no package of that name to give. The zip was taken for Lean; nothing else needed it.  
- A module that ends the process takes all that stand behind it along (run 1).  
