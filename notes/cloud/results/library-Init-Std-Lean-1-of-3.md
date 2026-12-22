# library: Init Std Lean, part 1 of 3

Commit c6b27f2, Linux x86_64, 785 of 785 files, 2026-12-22 17:22:10.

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
    773 alike
     10 differs
      2 same-content
```

## What the 12 are

Each was compiled again by wean and by the toolchain's own `lean`, both with the options of `test/backend/compare.sh`, and compared with the shipped files; for `.ir` the traces of `trace.compiler.ir.result` were compared too.

| cause | modules | wean's fault |
|---|---|---|
| a literal over `2 ^ 31 - 1` is taken for a big number in the compiled code | 9 | yes |
| big numbers are shared where Lean stores them twice | 2 | yes |
| Lean's own binary does not give the shipped files either | 1 | no |

No module failed to compile, stopped or was too slow.

### 1. The largest small number (9)

`Init.Data.Range.Polymorphic.UInt`, `Lean.Compiler.IR.EmitLLVM`, `Lean.Compiler.LCNF.{EmitC,ToImpureType}`, `Lean.Meta.Tactic.Simp.BuiltinSimprocs.UInt`, `Std.Time.Date.Basic`, `Std.Time.Date.Unit.Day`, `Std.Time.Time.Unit.Basic`, `Std.Time.Zoned.Database.Windows`: only `.ir`. The toolchain's `lean` gives the shipped file for all 9. In the traces nothing else differs than the type of such a literal and the `dec` that follows from it.

```lean
def h (n : Nat) : Nat := 4294967296 + n
```

- Lean: `let x_2 : tagged := 4294967296;`
- wean: `let x_2 : tobj := 4294967296;`, and `dec x_2;` after its use

`tryCorrectLetDeclType` (`lean/src/Lean/Compiler/LCNF/ExplicitBoxing.lean:307`) makes a literal `tagged` up to `Lean.maxSmallNat`. `#eval Lean.maxSmallNat` is 9223372036854775807 in Lean and 2147483647 in wean, from `lean_max_small_nat` in `wean/Runtime/Toolchain.lean:19`. That is right for a word of 32 bits, so the code is not wrong for wean's own programs; it is not that of Lean's release of 64 bits. Below `2 ^ 32` both say `tagged`, by `litValueImpureType` (`LCNF/ToImpure.lean:88`), which does not ask for the word.

### 2. Big numbers shared (2)

`Init.Data.UInt.Basic`, `Init.Data.SInt.Lemmas`: `.olean.private`, counted as `same-content`. The first object that differs was not looked for again.

```lean
theorem t : USize.size ≤ 2 ^ 64 := by cases USize.size_eq <;> simp [*]
```

- Lean: `.olean` of 12592 bytes
- wean: 12416 bytes

### 3. Lean's own binary differs too (1)

`Lean.Elab.App`: `.olean.private`, `.ir`, `.ilean`. wean's files are those of the toolchain's `lean`, byte for byte.

### Not seen in a module, but still different

A recursor's bound names. `Std.Data.DHashMap.Raw`, which differed by it in an earlier run, is alike.

```lean
inductive T : (Nat → Nat) → Prop
  | a : T (fun x => x) → T (fun z => z) → T id
#check @T.rec
```

- Lean: `… → motive (fun x => x) a → motive (fun z => z) a_1 → …`
- wean: `… → motive (fun x => x) a → motive (fun x => x) a_1 → …`

## The box

4 processors, 16087 MB, 16 minutes for the part and about 5 for the setup and the checks. Nothing of the note failed.
