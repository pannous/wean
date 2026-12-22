# library: Init Std Lean lake/Lake, part 2 of 3

Commit 1fe84f5, Linux x86_64, 837 of 837 files, 2026-12-22 19:54:30.

```
differs	lean/src/Init/Data/OfScientific.lean	exit 0: ir  
differs	lean/src/Init/Data/Range/Polymorphic/SInt.lean	exit 0: olean.private ir  
differs	lean/src/Init/Data/SInt/Basic.lean	exit 0: ir  
differs	lean/src/Init/Data/UInt/BasicAux.lean	exit 0: ir  
differs	lean/src/Init/Prelude.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/IR/ToIR.lean	exit 0: ir  
differs	lean/src/Lean/Shell.lean	exit 0: ir  
differs	lean/src/Std/Time/DateTime/PlainDateTime.lean	exit 0: ir  
    829 alike
      8 differs
```

No module failed, stopped or was too slow, and no `.ilean`, `.olean`, `.olean.server` or `.ir.sig` differs. This job compares files, so it is no test of refusals. All modules of `lake/Lake` in this part are alike. The eight are those that differed at commit c6b27f2 (`library-Init-Std-Lean-2-of-3.md`), with the same files.

## The causes

The eight were compiled once more by wean and by the toolchain's `lean`, with the options of `test/backend/compare.sh`, and again with `trace.compiler.ir.result`. That `lean` gives the shipped files byte for byte for all eight, so each difference is wean's.

| cause | modules | what differs |
|---|---|---|
| the word has 32 bits: a literal from 2^32 on is no small number | all 8 | `.ir` |
| two equal big numbers become one | `Init.Data.Range.Polymorphic.SInt` | `.olean.private`, in sharing only |

### The word has 32 bits

First object that differs: the type of a literal, `tagged` in Lean's, `tobj` in wean's; in most a `dec` of it follows in wean's. In the traces of the eight no other line differs.

| module | literals |
|---|---|
| `Init.Prelude`, `Init.Data.UInt.BasicAux`, `Lean.Compiler.IR.ToIR`, `Lean.Shell` (twice) | 4294967296 |
| `Init.Data.SInt.Basic` | 4294967296, 9223372036854775807 |
| `Init.Data.Range.Polymorphic.SInt` | 9223372036854775807 |
| `Init.Data.OfScientific` | 9007199254740992 |
| `Std.Time.DateTime.PlainDateTime` | 60000000000, 3600000000000 |

```lean
module
set_option trace.compiler.ir.result true
public def last : Nat := 4294967295
public def first : Nat := 4294967296
public def h (n : Nat) : Nat := 4294967296 + n
```

- Lean: `tagged` for all three literals
- wean: `last` has `let x_1 : tagged := 4294967295`, `first` has `let x_1 : tobj := 4294967296`, `h` has `let x_2 : tobj := 4294967296` and `dec x_2` after its use

2147483647 and 2147483648 are `tagged` in both.

### Two equal big numbers become one

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` has 11936 bytes, wean's 11736. For the module itself `test/backend/same_content.py` finds the same content in its files other than `.ir`; the row says `differs` for the `.ir`.

## The box

`nproc` 4, 16 GB of memory, 27 minutes for the part and 18 for the setup with its checks, of which `scripts/wasm.sh wean` takes 10. Every step worked as written. `RUNNERS` has no effect on `library`: `test/backend/compare.sh` takes `AT_ONCE`, else `nproc`.
