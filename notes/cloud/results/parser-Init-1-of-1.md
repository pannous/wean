# parser: Init, part 1 of 1

Commit 7b059c3, Linux x86_64, 648 of 648 files, 2026-12-22 11:28:24.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
alike: 648 of 648 files whole, 39309 of 39309 commands before the first difference
```

## Reproducers  

None: no file differs. The reproducers of the parts of 2 at 7a680e4 were compared again, all six alike to their ends: `open List in`, `open scoped Lean in`, `open Lean in` after `prelude` and `import Init.Notation`, `open Std.HashSet in` after its import, and the two forms no file of Std shows, `def a := open Lean in 1` and `theorem a : True := by open Lean in trivial`.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. This part took 3.3 minutes beside the reading of Std, the part of Std 2.5, all from the setup on 15.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- Three steps ran side by side: `test_compare.sh` beside `--warm Init` (156 seconds), Lean's answers for all 1136 files (`compare.sh --lean`) beside the same warming, and `--warm Std` (126 seconds) beside this part. The two parts themselves ran one after the other.  
- `refresh-seed.sh --fetch` prints curl's 404 for a Linux archive first, as the note says. Every step worked as written.  
