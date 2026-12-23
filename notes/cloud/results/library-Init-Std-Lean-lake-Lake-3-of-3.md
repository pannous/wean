# library: Init Std Lean lake/Lake, part 3 of 3

Commit a853803, Linux x86_64, 837 of 837 files, 2026-12-23 17:29:06.

```
same-content	lean/src/Init/GrindInstances/ToInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    836 alike
      1 same-content
```

No module failed, stopped or was too slow. The counts are those of 1cee4f6. No case where wean accepts what Lean refuses showed itself here: `library` compiles only what Lean accepts.  

## A big number shared where Lean has it twice: 1 module, the same content  

`Init.GrindInstances.ToInt`, `olean.private` only, as in the last run.  

```lean
module
theorem w : Int64.size = 18446744073709551616 := by rw [Int64.size]
```

Both accept it without a message, and `test/backend/same_content.py` finds the files the same. What differs in `olean.private` of this file is a second big number:  

- Lean: 3504 bytes, the number's object at byte 856 and again at 1344 (its limbs at 880 and 1368)  
- wean: 3328 bytes, the object at 856 only  

`olean` and `olean.server` of this file are equal byte for byte.  

## The box  

`nproc` 4, 16 GB, `RUNNERS` 3, 14 minutes for the part, on the box and the setup of `read` 3 of 3. Every step worked as written.  
