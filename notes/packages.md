# Packages of others  

`test/backend/packages.sh` builds the packages of `test/backend/packages.txt` twice, by wean's lake and lean and by Lean's own, and compares (`test/backend/same_build.py`):  

- every module: its files byte for byte (`.olean`, `.olean.server`, `.olean.private`, `.ir.sig`, `.ir`, `.ilean`), else by content, and every message lake keeps for it. A package's tests are modules (`#guard_msgs`, `example`), so they count as such.  
- every command that `packages.txt` runs, such as a linter or a program of the package: output, exit and written files.  

A module that wean makes and Lean does not is `WORST`.  

```bash
bash test/backend/packages.sh Qq batteries          # these, after `scripts/wasm.sh wean` and `lake`
bash test/part.sh package 1/1                       # all, with a report in notes/cloud/results
```

Sources come from GitHub at pinned revisions and stay with both builds and their logs in `data/packages/{wean,lean}/<package>`. What a package needs is taken from beside it by lake's `--packages`, so it is built once. Neither build starts npm: `npm` in its `PATH` refuses aloud. ProofWidgets' release brings its scripts ready made, which lake takes as they are.  

The packages are released for Lean 4.34.0 and are built here by 4.34.1, on both sides.  

Not compared: the `.c` files lake asks for (wean writes a note of the module there), compiled programs as files, modules a package builds in no library (`LeanSearchClientTest.LoogleExamples` and `StateSearchExamples` ask servers on the net), Mathlib.  
