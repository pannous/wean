# library: Init Std Lean lake/Lake, part 3 of 3

Commit 5eee666, Linux x86_64, 837 of 837 files, 2026-12-22 22:30:27.

```
same-content	lean/src/Init/GrindInstances/ToInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    836 alike
      1 same-content
```

No module failed, stopped or was too slow. The six modules whose `ir` differed in the last run (1fe84f5), where a number from 2^32 on was `tobj`, are alike now. No case where wean accepts what Lean refuses showed itself here: `library` compiles only what Lean accepts.  

## A big number shared where Lean has it twice: 1 module, the same content  

`Init.GrindInstances.ToInt`, `olean.private` only, as in the last run.  

```lean
module  
theorem w : Int64.size = 18446744073709551616 := by rw [Int64.size]  
```

Both accept it without a message, and `test/backend/same_content.py` finds the files the same. The first object that differs in `olean.private` is a second big number:  

- Lean: 3504 bytes, 102 objects, `18446744073709551616` as a big number at 856 and again at 1344  
- wean: 3328 bytes, 96 objects, that number at 856 only; the five other objects that Lean has more are of 16 to 32 bytes  

`olean` and `olean.server` of this file are equal byte for byte.  

## The box  

`nproc` 4, 16 GB, 10 minutes for the setup and the checks, 14 for the part. Every step worked as written; the box has no `zstd`, so Lean came as the zip.  
