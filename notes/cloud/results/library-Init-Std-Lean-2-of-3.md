# library: Init Std Lean, part 2 of 3

Commit c6b27f2, Linux x86_64, 784 of 784 files, 2026-12-22 17:20:43.

```
differs	lean/src/Init/Data/OfScientific.lean	exit 0: ir  
differs	lean/src/Init/Data/Range/Polymorphic/SInt.lean	exit 0: olean.private ir  
differs	lean/src/Init/Data/SInt/Basic.lean	exit 0: ir  
differs	lean/src/Init/Data/UInt/BasicAux.lean	exit 0: ir  
differs	lean/src/Init/Prelude.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/IR/ToIR.lean	exit 0: ir  
differs	lean/src/Lean/Shell.lean	exit 0: ir  
differs	lean/src/Std/Time/DateTime/PlainDateTime.lean	exit 0: ir  
    776 alike
      8 differs
```

No module failed, stopped or was too slow, and no `.ilean`, `.olean`, `.olean.server` or `.ir.sig` differs. No case was seen where wean accepts what Lean refuses; `library` compares files, so it is no test of refusals.

## The causes

The eight were compiled once more by wean and by the toolchain's `lean`, both with the options of `compare.sh` and `trace.compiler.ir.result`. That `lean` gives the shipped files byte for byte for all eight, so each difference is wean's.

| cause | modules | what differs |
|---|---|---|
| the word has 32 bits: a literal from 2^32 on is no small number | all 8 | `.ir` |
| two equal big numbers become one | `Init.Data.Range.Polymorphic.SInt` | `.olean.private`, in sharing only |

`Init.Data.String.Pattern.Basic`, `Init.Data.String.Slice`, `Init.WF` and `Lean.Elab.Do.Basic`, which differed at commit 479cc7f, are alike.

### The word has 32 bits

`.ir`. First object that differs: the type of a literal, `tagged` in Lean's, `tobject` in wean's; where the literal is not given away, a `dec` of it follows in wean's. In the traces of the eight no other line differs. The literals:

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
```

- Lean: `let x_1 : tagged := 4294967295`, `let x_1 : tagged := 4294967296`
- wean: `let x_1 : tagged := 4294967295`, `let x_1 : tobj := 4294967296`

Where it comes from, read in Lean's source: `litValueImpureType` (`Lean/Compiler/LCNF/ToImpure.lean:88`) makes a literal below `UInt32.size` `tagged` and any other `tobject`; then `tryCorrectLetDeclType` (`Lean/Compiler/LCNF/ExplicitBoxing.lean:307`) makes it `tagged` up to `maxSmallNat`, which follows the word of the machine the compiler runs on. So the limit is 2^32, not 2^31 as the report on commit 479cc7f said.

For programs of 32 bits wean's answer is the right one; for files that are to equal those of Lean's 64-bit release it is not. The other side of the same rule, not tried: literals from 2^31 to 2^32 - 1 are `tagged` in wean too, though a word of 32 bits does not hold them as small numbers, so no `inc` or `dec` is written for them.

### Two equal big numbers become one

`Init.Data.Range.Polymorphic.SInt`: `.olean.private`, 1086488 bytes against Lean's 1086544. `test/backend/same_content.py` finds the content of its files other than `.ir` the same; the row says `differs` for the `.ir`. The file:

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` has 11936 bytes, wean's 11736, with the same content. What keeps the two apart in Lean was not found.

## The box

`nproc` 4, 16 GB of memory, 15 minutes for the part (`scripts/wasm.sh wean` among them), about 5 for the setup. Every step worked as written, the seed's 404 for a Linux archive foretold. The two checks before `library` were run as one call with both files: `2 alike`. `RUNNERS` has no effect on `library`: `test/backend/compare.sh` takes `AT_ONCE`, else `nproc`.
