# library: Init Std Lean lake/Lake, part 3 of 3  

Commit 1fe84f5, Linux x86_64, 837 of 837 files, 2026-12-22 19:39:02.  

```
differs	lean/src/Init/Data/Float/Model/Unpacked/Operations/ToNat.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/LCNF/ToImpure.lean	exit 0: ir  
differs	lean/src/Lean/Meta/Tactic/BVDecide/Normalize/EmbeddedConstraint.lean	exit 0: ir  
differs	lean/src/Std/Time/Date/Unit/Week.lean	exit 0: ir  
differs	lean/src/Std/Time/Time/PlainTime.lean	exit 0: ir  
differs	lean/src/Std/Time/Zoned/Database/TzIf.lean	exit 0: ir  
same-content	lean/src/Init/GrindInstances/ToInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    830 alike
      6 differs
      1 same-content
```

No module failed, stopped or was too slow. The seven that are not alike are those of the last run (c6b27f2), by the same two causes; Lake's modules of this part are all alike. No case where wean accepts what Lean refuses showed itself here: `library` compiles only what Lean accepts.  

## 1. A number from 2^32 on is `tobj` in the compiled code, not `tagged`: 6 modules, `ir` only  

Found by `trace.compiler.ir.result` of both commands on the whole module; these are all the lines that differ.  

| module | the numbers whose type differs | a `dec` more in wean's |  
|---|---|---|  
| `Init.Data.Float.Model.Unpacked.Operations.ToNat` | `4294967296`, `9223372036854775807` | after the second |  
| `Lean.Compiler.LCNF.ToImpure` | `4294967296` | yes |  
| `Lean.Meta.Tactic.BVDecide.Normalize.EmbeddedConstraint` | `4294967296` | no |  
| `Std.Time.Date.Unit.Week` | `604800000000000` | no |  
| `Std.Time.Time.PlainTime` | `3600000000000`, `60000000000` | no |  
| `Std.Time.Zoned.Database.TzIf` | `4294967296` | yes |  

```lean
set_option trace.compiler.ir.result true
def f (_ : Unit) : Nat := 4294967296
```

- Lean: `let x_2 : tagged := 4294967296;`  
- wean: `let x_2 : tobj := 4294967296;`  

`wean/Runtime/Toolchain.lean` answers `lean_max_small_nat` with `2 ^ 31 - 1`, the number of its own 32-bit word; Lean's 64-bit release has `2 ^ 63 - 1`. That this is the cause is read from the source, not tried by a change.  

## 2. A big number shared where Lean has it twice: 1 module, the same content  

`Init.GrindInstances.ToInt`, `olean.private`.  

```lean
theorem w : Int64.size = 18446744073709551616 := by rw [Int64.size]
```

Both accept it without a message. Lean's module file has 5744 bytes, wean's 5568, and `test/backend/same_content.py` finds them the same.  

## The box  

`nproc` 4, 16 GB, 9 minutes for the setup and the checks, 15 for the part. Every step worked as written.  
