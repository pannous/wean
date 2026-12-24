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
- **Memory**: addresses have 32 bits, and Mathlib's files would fill them. Of a module that another part checks only the public part stays, as Lean imports it; the axioms and hidden bodies below it are read once and kept as names and fingerprints (`remains` in `Library.lean`). Before a region is given back nothing may point into it: names are copied with their numbers, for a large number is an object too.  
- **`simp` writes many lemmas anew**: one statement has up to 975 names, nearly all private copies (`_simp_1_3`).  

- **All 2,520 modules of the library** have a file. `Init`, `Std`, `Lean` and `Lake` reach only 2,491: Lake's command line, its reader of lakefiles and the four programs are imported by none of them. Hence the root `Lake.All`, and `LakeMain`, `Leanc`, `LeanChecker` and `LeanIR` each on its own, as each has a `main`. These 29 modules hold 284 theorems.  

| library | modules | theorems | wean's seconds | Lean's seconds |  
|---|---|---|---|---|  
| Init | 649 | 45,719 | 147 | 49 |  
| Std | 489 | 34,856 | 128 | 45 |  
| Lean | 1218 | 9,420 | 53 | 19 |  
| Lake, the four programs | 164 | 1,559 | 21 | 2 |  
| Batteries | 192 | 5,220 | 39 | 8 |  
| Aesop | 132 | 771 | 2 | 1 |  
| ProofWidgets | 24 | 373 | 1 | 0 |  
| ImportGraph | 31 | 212 | 0 | 0 |  
| Plausible, Cli, Qq, LeanSearchClient | 34 | 226 | 3 | 1 |  
| all | 2933 | 98,356 | 399 | 128 |  

No theorem is without a record, and the two checkers differ in none. 83,677 statements are different; 4,398 records have more than one name; 219 rest on axioms that Lake declares for its data types, which a reader has to allow. The index has 11.5 MB, the records of both checkers packed 8.8 MB; one lookup takes about 0.03 ms on an idle machine, 0.1 ms on a busy one.  
