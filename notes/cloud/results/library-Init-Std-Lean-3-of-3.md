# library: Init Std Lean, part 3 of 3

Commit 479cc7f, Linux x86_64, 784 of 784 files, 2026-12-22 16:10:05.

```
differs	lean/src/Init/Control/Lawful/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Char/Ordinal.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/List/MinMaxIdx.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/Range/Polymorphic/PRange.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/String/TakeDrop.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/GetElem.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/GrindInstances/ToInt.lean	exit 0: olean.private  
differs	lean/src/Lean/Data/Json/FromToJson/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Std/Data/Iterators/Producers/Monadic/Vector.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Std/Sat/AIG/CNF.lean	exit 0: olean olean.server olean.private  
    774 alike
     10 differs
```

No module failed, stopped or was too slow; every `.ilean` is alike. The ten that differ have four causes, found by walking both files from the root to the first objects that differ, and by giving the toolchain's own `lean` the same command line.

## 1. The comparison's options, no fault of wean: 6 modules

`Init.Data.Char.Ordinal`, `Init.Data.List.MinMaxIdx`, `Init.Data.Range.Polymorphic.PRange`, `Init.Data.String.TakeDrop`, `Lean.Data.Json.FromToJson.Basic`, `Std.Data.Iterators.Producers.Monadic.Vector`: `olean`, `olean.server`, `olean.private`.

First object: in the entries of `Lean.Doc.deferredCheckExt`, the options in force. Lean's build passes options that `test/backend/compare.sh` does not. The toolchain's `lean`, called as the comparison calls wean, writes the same bytes as wean, and they differ from the shipped ones too. With

```
-Dinterpreter.prefer_native=false -Dlinter.coreInternal=true -Dpp.rawOnError=true -Dinternal.parseQuotWithCurrentStage=true
```

wean's files of all six are the shipped ones, byte for byte. The other four modules differ with these options as without.

## 2. A recursor loses the `mdata` of a field's type: 2 modules

`Init.GetElem` (`LawfulGetElem.rec`, `.casesOn`, `.recOn`; mark `save_info`) and `Std.Sat.AIG.CNF` (`Cache.IsExtensionBy.rec`, `.casesOn`, `.recOn`; mark `noImplicitLambda`): `olean`, `olean.server`, `olean.private`. The constructors are alike.

```lean
structure S (c : Nat → Option Nat) : Prop where
  a (i : Nat) : (c i).getD 0 = match c i with | some e => e | none => default := by
    intros; sorry
```

Both print the same; in the module file the type of `S.rec` has `mdata save_info` around the `match` for Lean, and the bare `match` for wean. `wean/Kernel/Environment.lean` reads `mdata` as `.marked` of the inner term alone.

## 3. A recursor takes the name of another binder: 1 module

`Init.Control.Lawful.Basic` (`LawfulApplicative.rec`, `.casesOn`, `.recOn`): `olean`, `olean.server`, `olean.private`. First object: the binder `x._@…_hyg.46` is `x._@…_hyg.31` in wean's.

```lean
inductive I (g : Nat → Nat) where
  | a : (fun x => g x) = (fun y => g y) → I g
#check @I.rec
```

- Lean: `… ((a : (fun x => g x) = fun y => g y) → motive ⋯) → …`
- wean: `… ((a : (fun x => g x) = fun x => g x) → motive ⋯) → …`

Seen in what is printed, not only in the file. Likely why: the kernel's terms are one object where they are equal, and all `Label`s are equal (`wean/Kernel/Terms.lean`), so the first of two terms that differ only in binder names stands for both.

Neither 2 nor 3 changes what a term means or a verdict.

## 4. A big number shared where Lean has it twice: 1 module

`Init.GrindInstances.ToInt`: `olean.private` only. Every value is alike; `18446744073709551616`, and the terms that hold it, are written once by wean and twice by Lean (in `Lean.Grind.instOfNatInt64SintOfNatNat`).

```lean
theorem w : Int64.size = 18446744073709551616 := by rw [Int64.size]
```

Both accept it without a message; the module files differ. With `rfl` for the proof they are alike, and so they are with `Int8.size` and `256`, or with a definition of the same file in place of `Int64.size`. So it takes a number over 64 bits that comes from an imported module. Why Lean keeps two was not found.

## The box

`nproc` 4, 16 GB, 13 minutes for the part (4 modules at a time), 5 for the setup. Every step worked as written, but `RUNNERS` has no effect on `library`: `test/backend/compare.sh` takes `AT_ONCE`, else `nproc`. The checks of section 2 for `library` were run as one call with both files: `2 alike`.
