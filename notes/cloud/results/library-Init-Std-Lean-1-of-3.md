# library: Init Std Lean, part 1 of 3

Commit 479cc7f, Linux x86_64, 785 of 785 files, 2026-12-22 16:17:25.

```
differs	lean/src/Init/Control/MonadAttach.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/ByteArray/Bootstrap.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Iterators/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/List/MinMaxOn.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Range/Polymorphic/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Range/Polymorphic/Iterators.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Range/Polymorphic/Nat.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Range/Polymorphic/RangeIterator.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/SInt/Lemmas.lean	exit 0: olean.private  
differs	lean/src/Init/Data/String/Lemmas/Pattern/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/String/Search.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/UInt/Basic.lean	exit 0: olean.private  
differs	lean/src/Lean/Elab/App.lean	exit 0: olean.private ilean  
differs	lean/src/Std/Data/DHashMap/Raw.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Std/Data/Iterators/Producers/Range.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Std/Data/Iterators/Producers/Vector.lean	exit 0: olean olean.server olean.private  
    769 alike
     16 differs
```

## What the 16 are

Each was compiled again by wean and by the toolchain's own `lean`, both with the options Lean's build passes, and compared with the shipped files.

| cause | modules | wean's fault |
|---|---|---|
| options of Lean's build are not passed by `test/backend/compare.sh` | 12 | no |
| Lean's own binary does not give the shipped files either | 1 | no |
| a recursor's bound names come from another term equal up to names | 1 | yes |
| big numbers are shared where Lean stores them twice | 2 | yes |

No module failed to compile, stopped or was too slow. In the three true differences the terms are the same up to bound names and sharing.

### 1. Options that are not passed (12)

`Init.Control.MonadAttach`, `Init.Data.ByteArray.Bootstrap`, `Init.Data.Iterators.Basic`, `Init.Data.List.MinMaxOn`, `Init.Data.Range.Polymorphic.{Basic,Iterators,Nat,RangeIterator}`, `Init.Data.String.Lemmas.Pattern.Basic`, `Init.Data.String.Search`, `Std.Data.Iterators.Producers.{Range,Vector}`: `.olean`, `.olean.server`, `.olean.private`.

First object that differs (looked at in `MonadAttach`): the options kept in an entry of `Lean.Doc.deferredCheckExt`, a module's docstring checks put off till later. With these options all four files of all 12 are the shipped ones, byte for byte:

```
-Dlinter.coreInternal=true -DElab.async=true -Dpp.rawOnError=true -Dinterpreter.prefer_native=false -Dinternal.parseQuotWithCurrentStage=true
```

Without them wean's files of the 10 modules of Init are those of the toolchain's `lean` without them. The 769 alike were not run again with the options.

### 2. Lean's own binary differs too (1)

`Lean.Elab.App`: `.olean.private`, `.ilean`. First object: the value of the declaration that `@[builtin_term_elab namedPattern] def elabNamedPattern` adds. The shipped files name `namedPattern` of `Init.Prelude`, the toolchain's `lean` and wean name `Lean.Parser.Term.namedPattern`. With the options wean's two files are those of the toolchain's `lean`, byte for byte. Probably the shipped file was made by an earlier stage of Lean's build; not checked.

### 3. A recursor's bound names (1)

`Std.Data.DHashMap.Raw`: `.olean`, `.olean.server`, `.olean.private`. First object: the type of `Std.DHashMap.Raw.WF.below.constModify₀`, a bound `x` with the macro scope 39 where Lean has 26; the same in `WF.recOn`.

```lean
inductive T : (Nat → Nat) → Prop
  | a : T (fun x => x) → T (fun z => z) → T id
#check @T.rec
```

- Lean: `… → motive (fun x => x) a → motive (fun z => z) a_1 → …`
- wean: `… → motive (fun x => x) a → motive (fun x => x) a_1 → …`

`T.rec` itself has the other name, so the kernel gives it (`wean/Kernel/`). There terms that differ only in bound names have one `number` and each its own `dress` (`Terms.lean`), so a cache keyed by the number that hands out the first dress is the likely place; not traced.

### 4. Big numbers shared (2)

`Init.Data.UInt.Basic`, `Init.Data.SInt.Lemmas`: `.olean.private`. The object graphs are equal, only what is stored once and what twice differs. `USize.size_le`: Lean 267 objects of which 261 differ, wean 261; in `SInt.Lemmas` ten theorems, such as `Int64.minValue_le` (262 against 259).

```lean
theorem t : USize.size ≤ 2 ^ 64 := by cases USize.size_eq <;> simp [*]
```

- Lean: `.olean` of 12592 bytes, the literal `18446744073709551616` and the 5 terms above it stand twice
- wean: 12416 bytes, each stands once

The same with `2 ^ 64` and `n = 4294967296 ∨ n = 18446744073709551616` as a hypothesis on a variable is alike. What in Lean keeps the two apart was not found.

## The box

4 processors, 16087 MB, 19 minutes for the part and the setup 5. Nothing of the note failed. `RUNNERS` has no effect on `library`: `test/backend/compare.sh` reads `AT_ONCE`, which is `nproc` by default.
