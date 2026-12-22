# library: Init Std Lean lake/Lake, part 1 of 3

Commit 1fe84f5, Linux x86_64, 838 of 838 files, 2026-12-22 19:49:40.

```
differs	lean/src/Init/Data/Range/Polymorphic/UInt.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/IR/EmitLLVM.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/LCNF/EmitC.lean	exit 0: ir  
differs	lean/src/Lean/Compiler/LCNF/ToImpureType.lean	exit 0: ir  
differs	lean/src/Lean/Elab/App.lean	exit 0: olean.private ir ilean  
differs	lean/src/Lean/Meta/Tactic/Simp/BuiltinSimprocs/UInt.lean	exit 0: ir  
differs	lean/src/Std/Time/Date/Basic.lean	exit 0: ir  
differs	lean/src/Std/Time/Date/Unit/Day.lean	exit 0: ir  
differs	lean/src/Std/Time/Time/Unit/Basic.lean	exit 0: ir  
differs	lean/src/Std/Time/Zoned/Database/Windows.lean	exit 0: ir  
same-content	lean/src/Init/Data/SInt/Lemmas.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
same-content	lean/src/Init/Data/UInt/Basic.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    826 alike
     10 differs
      2 same-content
```

## The causes

The 12 are the same as in the run of commit c6b27f2; the modules of Lake, new in this part, are all alike. Each of the 12 was compiled again by wean and by the toolchain's `lean`, with the options of `test/backend/compare.sh`, and both compared with the shipped files and object by object with each other. No module failed to compile, stopped or was too slow.

| modules | cause | whose |
|---|---|---|
| 9 | a literal from `2 ^ 32` on is taken for a big number in the compiled code | wean |
| 2 | a big number read from an import and one made in the file become one object, where Lean keeps two | wean, the content is the same |
| 1 | Lean's own binary does not give the shipped files either | not wean's |

### 1. A literal from 2 ^ 32 on (9 modules, only `.ir`)

Lean's own binary gives the shipped file for all 9. The first object that differs is in each a `let` whose type is `tagged` in Lean and `tobj` in wean; a `dec` after its use may follow from it.

| module | declaration | literal |
|---|---|---|
| Init.Data.Range.Polymorphic.UInt | `UInt32.instUpwardEnumerable._lam_1` | 4294967296 |
| Lean.Compiler.IR.EmitLLVM | `Lean.IR.EmitLLVM.emitNumLit` | 4294967296 |
| Lean.Compiler.LCNF.EmitC | `Lean.Compiler.LCNF.emitLetDecl.emitLit._redArg` (private) | 4294967296 |
| Lean.Compiler.LCNF.ToImpureType | `Lean.Compiler.LCNF.impureTypeForEnum` (private) | 4294967296 |
| Lean.Meta.Tactic.Simp.BuiltinSimprocs.UInt | `USize.reduceToNat._redArg` | 4294967296 |
| Std.Time.Date.Basic | `Std.Time.instHAddOffsetOffset_2._lam_0._closed_0` | 60000000000 |
| Std.Time.Date.Unit.Day | `Std.Time.Day.Offset.toNanoseconds._closed_0` | 86400000000000 |
| Std.Time.Time.Unit.Basic | `Std.Time.Nanosecond.Offset.toHours._closed_0` | 3600000000000 |
| Std.Time.Zoned.Database.Windows | `repeatM.erased` specialized at `getZoneRules`, `._redArg._closed_0` | 32503690800 |

```lean
import Lean
#eval Lean.maxSmallNat
set_option trace.compiler.ir.result true in
def h (n : Nat) : Nat := 4294967296 + n
```

- Lean: `9223372036854775807`, `let x_2 : tagged := 4294967296;`
- wean: `2147483647`, `let x_2 : tobj := 4294967296;` and `dec x_2;` after its use

With 4294967295 both say `tagged`. The number comes from `lean_max_small_nat`, `mostSmallNumber` in `wean/Runtime/Toolchain.lean:19`: right for wean's word of 32 bits, not that of Lean's release.

### 2. Big numbers shared (2 modules, only `.olean.private`)

`Init.Data.UInt.Basic`, `Init.Data.SInt.Lemmas`. Smaller than the last reproducer, without `simp`:

```lean
theorem t : USize.size = 4294967296 ∨ USize.size = 18446744073709551616 := by have h := USize.size_eq; exact h
```

- Lean: `.olean` of 5056 bytes
- wean: 4816 bytes

The first object that differs is the type of `h`: in wean it is the type of `t`, in Lean a copy with the same content. The same number twice in one file, or twice from `2 ^ 64`, gives equal bytes (17 small theorems and definitions without an import's number beside its own tried).

Lean's `lean_sharecommon_eq` (`lean/src/runtime/sharecommon.cpp:12`) compares sizes before values. For a number of a loaded file `lean_object_data_byte_size` (`lean/src/runtime/object.cpp:238`) is the size written in the file, with the limbs behind it; for one on the heap it is that of the small object, without them. So they are never equal there, and all that stands on them is kept twice. This was read in the source, not tried in a debugger.

### 3. Lean's own binary differs too (1 module)

`Lean.Elab.App`: `.olean.private`, `.ir`, `.ilean`. wean's six files are those of the toolchain's `lean`, byte for byte. Between shipped and made here the first object that differs is the value of the definition `elabNamedPattern_1`.

### Not seen in a module, but still different

The recursor's bound names of the last report:

```lean
inductive T : (Nat → Nat) → Prop
  | a : T (fun x => x) → T (fun z => z) → T id
#check @T.rec
```

- Lean: `… → motive (fun x => x) a → motive (fun z => z) a_1 → …`
- wean: `… → motive (fun x => x) a → motive (fun x => x) a_1 → …`

## The box

4 processors, 16087 MB, `RUNNERS=4`; 24 minutes for the part, 2 of them its own building of `wean`, and 12 for the setup and the checks, 8 of them `scripts/wasm.sh wean`. Every step of the note worked as written. Two runs of `test/backend/compare.sh` at once need `--results`, for both write `data/lean/programs/rows.tsv` otherwise.
