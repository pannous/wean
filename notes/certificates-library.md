# The library of certificates  

A record for every theorem of Lean's library, of the packages and of Mathlib, by the rules of `notes/certificates.md`. One command checks all of Lean's library by wean's kernel and by Lean's own, and makes the index:  

```bash
bash test/certificates/library.sh 1/1 Init Std Lean Lake.All                       # Lean's library
bash test/certificates/library.sh 1/1 Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets
bash test/certificates/library.sh <number>/<parts>                                 # in the cloud, with Mathlib
```

The second one takes the packages that `test/backend/packages.sh` built. The index is `data/certificates/<part>.index`, where `<part>` is `certificates-` with the modules and the number of the part. It is generated and out of git, as the records beside it are (`<part>/wean`, `<part>/lean`, packed in `<part>.tar.xz`).  

The program is `certificates` (`probes/certificates/Main.lean`), built once by wean's lake and once by Lean's:  

```bash
certificates find <index> --import Init "∀ a b : Nat, a + b = b + a"   # proven as Nat.add_comm and Vector.append_reverse._proof_2
certificates find <index> --import Init --theorem Nat.add_comm
certificates compare <folder>…                                         # where checkers are not at one
bash probes/certificates/test/run.sh
```

- **Two checkers**: each replays every module by its own kernel, on the module files of its own library. A record names both if statement, axioms and `uses` are the same. A theorem that one of them has otherwise or not at all is named as `differs:`, and so is a module that one of them did not check; the command then ends with 1.  
- **Going on after a stop**: a module is left out if its records stand there, made by the same files of the same checker from the same module; any other are made anew.  
- **The files of the two libraries** are the same but for the private part of five modules (`Init.Data.UInt.Basic`, `Init.Data.SInt.Lemmas`, `Init.Data.Range.Polymorphic.SInt`, `Init.GrindInstances.ToInt`, `Lean.Elab.App`) and `Leanc`; their records are the same.  
- **What a record stands on**: a module is checked on top of its imports, and the imports by the same program, perhaps on another machine. Each module's file ends with a line that names the state of the module and of each import. `index` takes a module only if every import is there in the same state. The state is a sha256 over the sizes of the module's files and the states of its imports, so it tells versions apart, not forgeries: the records are to be made by who vouches for them.  
- **A lemma of several modules**: Lean writes `f.congr_simp` or `f.eq_1` into each module that needs it, so modules that do not import one another declare the same theorem. Each such proof is checked, the later ones by a name of their own (`ownProof?` in `Library.lean`), so that a record always rests on the proof of its own module.  
- **A survey first**: of every constant of every module the fingerprint, the axioms below it, and its place (`Survey` in `Library.lean`), in `<folder>.survey` beside the records. It is made once for all parts on a machine, holds as long as the checker's files and the modules are the same, and grows by further roots. `certificates survey` makes it alone, before several processes share it. It checks no proof, and nothing in it counts as checked.  
- **Memory**: addresses have 32 bits, Lean's library in wean's image takes 1.5 GB of them, and Mathlib's files would fill the rest. What a region leaves when it is given back serves neither small objects nor another region, so reading many files and giving them back costs as much as keeping them. Hence the survey is made in steps of `STEP_BYTES`, each by a process of its own. A part of the modules then lays only the constants that its own can reach, by the walk that also finds their axioms (`neededBy`, `groundOf`), and reads only the modules that hold these. A constant that is missing there makes the kernel refuse, never accept.  
- **How much that is**: in Lean's library the public parts of all 2,516 modules have 355 MB; 84 modules that stand together reach at most 9,700 constants of the others, 9 MB, in modules whose public parts have at most 104 MB. So a part is a stretch in the order of imports. Of the modules it reads the whole public part stays, also what is no constant.  
- **`simp` writes many lemmas anew**: one statement has up to 975 names, nearly all private copies (`_simp_1_3`).  

- **All 2,520 modules of the library** have a file. `Init`, `Std`, `Lean` and `Lake` reach only 2,491: Lake's command line, its reader of lakefiles and the four programs are imported by none of them. Hence the root `Lake.All`, and `LakeMain`, `Leanc`, `LeanChecker` and `LeanIR` each on its own, as each has a `main`. These 29 modules hold 284 theorems.  

| library | modules | theorems | wean's seconds | Lean's seconds |  
|---|---|---|---|---|  
| Init | 649 | 45,719 | 104 | 46 |  
| Std | 489 | 34,856 | 83 | 41 |  
| Lean | 1218 | 9,420 | 38 | 17 |  
| Lake, the four programs | 164 | 1,559 | 4 | 2 |  
| Batteries | 192 | 5,220 | 14 | 8 |  
| Aesop | 132 | 771 | 2 | 1 |  
| ProofWidgets | 24 | 373 | 1 | 0 |  
| ImportGraph | 31 | 212 | 0 | 0 |  
| Plausible, Cli, Qq, LeanSearchClient | 34 | 226 | 2 | 1 |  
| without Mathlib | 2933 | 98,356 | 253 | 118 |  
| Mathlib (`v4.34.1`) | 8530 | 449,598 | 8114 | 1936 |  
| all | 11,463 | 547,954 | | |  

No theorem is without a record, and the two checkers differ in none. The seconds are of checking alone, all processes together, on two machines: Mathlib's in the cloud (Linux x86_64), the others' on a Mac. The index holds 477,813 different statements in 478,382 records; 219 rest on axioms that Lake declares for its data types, which a reader has to allow. It has 69 MB, the records of both checkers packed 51 MB. Its checkers are wean's `wean.cwasm` e612696cc515… and Lean 4.34.1's `libleancpp.a` fdcc2c28ec7f…, alike in all six parts (`notes/cloud/results/certificates-*-of-6.md`); `certificates index` over the records of the parts, unpacked, makes it in 24 seconds with 2.7 GB.  

wean's Lean takes proofs from the index (`lean --certificates <index> <file>`, `notes/certificates-in-lean.md`), with the answer it gives without; CPU seconds:  

| file | without | with | proofs taken |  
|---|---|---|---|  
| `lean/src/Init/Data/BitVec/Lemmas.lean` | 25.8 | 4.8 | 937 |  
| `Batteries/Data/List/Lemmas.lean` | 8.3 | 2.1 | 271 |  
