# library: Init Std Lean, part 3 of 3

Commit c6b27f2, Linux x86_64, 784 of 784 files, 2026-12-22 17:17:55.

```
differs	lean/src/Init/Data/Float/Model/Unpacked/Operations/ToNat.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/LCNF/ToImpure.lean	exit 0: ir  
differs	lean/src/Lean/Meta/Tactic/BVDecide/Normalize/EmbeddedConstraint.lean	exit 0: ir  
differs	lean/src/Std/Time/Date/Unit/Week.lean	exit 0: ir  
differs	lean/src/Std/Time/Time/PlainTime.lean	exit 0: ir  
differs	lean/src/Std/Time/Zoned/Database/TzIf.lean	exit 0: ir  
same-content	lean/src/Init/GrindInstances/ToInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    777 alike
      6 differs
      1 same-content
```

No module failed, stopped or was too slow; every `.olean`, `.olean.server`, `.ir.sig` and `.ilean` is alike, and every `.olean.private` but one. The seven that are not alike have two causes, found by walking both files from the root to the first objects that differ. For the six of cause 1 the toolchain's own `lean`, given the comparison's command line, writes the shipped `.ir` byte for byte, and wean writes the same other bytes each time.

## 1. A number from 2^32 on is `tobject` in the compiled code, not `tagged`: 6 modules, `ir` only

| module | first object that differs |
|---|---|
| `Init.Data.Float.Model.Unpacked.Operations.ToNat` | `Float.Model.UnpackedFloat.toInt64._closed_4`: the type of `9223372036854775807` |
| `Lean.Compiler.LCNF.ToImpure` | the type of `4294967296` before `Nat.decLt` |
| `Lean.Meta.Tactic.BVDecide.Normalize.EmbeddedConstraint` | `embeddedConstraintPass._lam_0._closed_4`: the type of `4294967296` |
| `Std.Time.Date.Unit.Week` | `Std.Time.Week.Offset.toNanoseconds._closed_0`: the type of `604800000000000` |
| `Std.Time.Time.PlainTime` | `Std.Time.PlainTime.toNanoseconds._closed_1`: the type of `60000000000` |
| `Std.Time.Zoned.Database.TzIf` | the type of `4294967296` before `Nat.sub` |

```lean
set_option trace.compiler.ir.result true
def f (_ : Unit) : Nat := 4294967296
```

- Lean: `let x_2 : tagged := 4294967296;`
- wean: `let x_2 : tobj := 4294967296;`

In `ToNat`, `ToImpure` and `TzIf` a `dec` of the number follows in wean's code that Lean's has not, so the file is longer. `2147483648` and `9223372036854775808` are alike in both; `4294967296`, `60000000000` and `9223372036854775807` differ.

Why, read from the source and not tried by a change: `tryCorrectLetDeclType` (`lean/src/Lean/Compiler/LCNF/ExplicitBoxing.lean`) makes a literal `tagged` up to `maxSmallNat`; below 2^32 `ToImpure.lean` has done so already. `wean/Runtime/Toolchain.lean` answers `lean_max_small_nat` with `2 ^ 31 - 1`, the 64-bit release with `2 ^ 63 - 1`. The number is that of wean's 32-bit word, so the code is right for wean's own machine; it is Lean's file that it is not. Whoever changes the answer should see that wean's backend and interpreter take a `tagged` number over 31 bits, which is an object there, as they must for the `.ir` Lean ships.

This is no step back: `test/backend/compare.sh` compares `.ir` since 7a6a908, after the last run of this part.

## 2. A big number shared where Lean has it twice: 1 module, the same content

`Init.GrindInstances.ToInt`: `olean.private`, as in the last run.

```lean
theorem w : Int64.size = 18446744073709551616 := by rw [Int64.size]
```

Both accept it without a message; Lean's module file has 5744 bytes, wean's 5568, and `test/backend/same_content.py` finds them the same.

## Since the last run (479cc7f)

Its ten modules are alike now but for `Init.GrindInstances.ToInt`. The reproducers of the recursor that lost `mdata` and of the one that took another binder's name give Lean's module file byte for byte.

## The box

`nproc` 4, 16 GB, 13 minutes for the part (4 modules at a time), 4 for the setup. Every step worked as written; `RUNNERS` has no effect on `library`. The checks of section 2 were run as one call with both files: `2 alike`.
