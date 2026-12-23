# The library of certificates  

A record for every theorem of Lean's library, of the packages and of Mathlib, by the rules of `notes/certificates.md`. The program is `certificates` (`probes/certificates/Main.lean`), compiled by wean's lake:  

```bash
cd probes/certificates && ../../data/lean/wean/bin/lake build
certificates write <folder> --checker "wean <commit>" [--part 1/6] [--of <module>] Init Std Lean Lake
certificates index <index> <folder>…
certificates find <index> --import Init "∀ a b : Nat, a + b = b + a"   # proven as Nat.add_comm, Nat.instCommutativeHAdd …
certificates find <index> --import Init --theorem Nat.add_comm
bash probes/certificates/test/run.sh
bash test/certificates/library.sh <number>/<parts>   # in the cloud, with Mathlib
```

- **What a record stands on**: a module is checked by wean's kernel on top of its imports, and the imports by the same program, perhaps on another machine. Each module's file ends with a line that names the state of the module and of each import. `index` takes a module only if every import is there in the same state. The state is a sha256 over the sizes of the module's files and the states of its imports, so it tells versions apart, not forgeries: the records are to be made by who vouches for them.  
- **Memory**: addresses have 32 bits, and Mathlib's files would fill them. Of a module that another part checks only the public part stays, as Lean imports it; the axioms and hidden bodies below it are read once and kept as names and fingerprints (`remains` in `Library.lean`). Before a region is given back nothing may point into it: names are copied with their numbers, for a large number is an object too.  
- **`simp` writes many lemmas anew**: one statement has up to 975 names, nearly all private copies (`_simp_1_3`).  

| library | modules | theorems | seconds of checking, one process |  
|---|---|---|---|  
| Init | 649 | 45,719 | 196 |  
| Std | 489 | 34,856 | 158 |  
| Lean | 1218 | 9,420 | 155 |  
| Lake | 135 | 1,275 | 11 |  

77,549 statements are different, 208 records rest on axioms that Lake declares for its data types. The index has 10.7 MB, the packed records 3.7 MB; one lookup takes about 0.1 ms.  
