# library: Init Std Lean, part 2 of 3

Commit 479cc7f, Linux x86_64, 784 of 784 files, 2026-12-22 16:20:08.

```
differs	lean/src/Init/Data/Range/Polymorphic/SInt.lean	exit 0: olean.private  
differs	lean/src/Init/Data/String/Pattern/Basic.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/Data/String/Slice.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Init/WF.lean	exit 0: olean olean.server olean.private  
differs	lean/src/Lean/Elab/Do/Basic.lean	exit 0: olean  
    779 alike
      5 differs
```

## The causes

Every module that differs was compiled once more by wean and by Lean 4.34.1 on this box, and the objects of the two files walked side by side. `Lean here` is that Lean with the options `compare.sh` gives.

| cause | modules | wean's fault |
|---|---|---|
| the options of Lean's release are not given | `Init.Data.String.Pattern.Basic`, `Init.Data.String.Slice` | no: wean = Lean here |
| terms that differ in a bound name only become one | `Init.WF`, `Lean.Elab.Do.Basic` | yes, in form only |
| two equal big numbers become one | `Init.Data.Range.Polymorphic.SInt` | yes, in form only |
| the word has 32 bits: `.ir`, which `compare.sh` does not look at | 8, of which 7 are counted as alike | yes, by the word |

No case was seen where wean accepts what Lean refuses. `library` compares files, so it is no test of refusals.

### The options of Lean's release are not given

`olean`, `olean.server` and `olean.private` differ, and Lean here differs from the shipped files just so. First object that differs: the set of options in an entry of an extension, which in the shipped file also has `linter.coreInternal`, `interpreter.prefer_native`, `internal.parseQuotWithCurrentStage` and `pp.rawOnError`. With

```
-Dlinter.coreInternal=true -Dinterpreter.prefer_native=false -Dpp.rawOnError=true -Dinternal.parseQuotWithCurrentStage=true
```

wean's files of both modules are the shipped ones, byte for byte. Proposal: `module` in `test/backend/compare.sh` gives these.

### Terms that differ in a bound name only become one

`Init.WF`: `olean`, `olean.server`, `olean.private`; first in `PSigma.RevLex.casesOn`, a binder `x✝` of macro scope 33, in wean's 23. `Lean.Elab.Do.Basic`: `olean`; first in `Lean.Elab.Do.DoOps.noConfusionType`, a binder `a✝`, in wean's `k`. wean gives the same file each time. The file for both compilers:

```lean
inductive R : (Nat → Nat) → (Nat → Nat) → Prop where
  | mk : (n : Nat) → R (fun x => n) (fun y => n)
set_option pp.explicit true
#check @R.rec
```

Lean: `(∀ (n : Nat), motive (fun x => n) (fun y => n) ⋯) → …`. wean: `(∀ (n : Nat), motive (fun x => n) (fun x => n) ⋯) → …`. So it is already in the recursor the kernel makes, and `R.casesOn` has it from there. The place in `wean/Kernel` was not found; that `noConfusionType` comes by the same way is likely, not shown.

### Two equal big numbers become one

`Init.Data.Range.Polymorphic.SInt`: `olean.private`, in `Int64.toBitVec_minValueSealed_eq_intMinSealed`. All values are equal, but the literal 2^63 is there twice in Lean's file and once in wean's, 56 bytes less. The file:

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` holds two objects 9223372036854775808, wean's one. The same with `Int32` and 32 is alike. The cause was not found: `ShareCommon.shareCommon'` makes one of two such numbers in both.

### The word has 32 bits

`compare.sh` compares neither `.ir` nor `.ir.sig`, though the release ships both for every module of this part. Compared by hand, all 784 `.ir.sig` are alike and 776 of 784 `.ir`. The others: `Init.Prelude`, `Init.Data.OfScientific`, `Init.Data.SInt.Basic`, `Init.Data.UInt.BasicAux`, `Init.Data.Range.Polymorphic.SInt`, `Lean.Compiler.IR.ToIR`, `Lean.Shell`, `Std.Time.DateTime.PlainDateTime`. Proposal: `module` compares these two as well.

 First object that differs: the type of a literal, `tagged` in Lean's, `tobject` in wean's, as a number from 2^31 on is no small one there; a `dec` follows for it. The file:

```lean
module
public def big : Nat := 4294967296
```

With `trace.compiler.ir.result` Lean says `let x_1 : tagged := 4294967296`, wean `let x_1 : tobj := 4294967296`. For a target of 32 bits this is right, for files that are to equal Lean's 64-bit release it is not.

## The box

nproc 4, 16 GB of memory, 22 minutes for the part, 2.5 for `scripts/wasm.sh wean`. Every step of the note worked as written, the seed's 404 for a Linux archive foretold. `RUNNERS` was 3, but the comparison of `library` does not look at it: `AT_ONCE` is `nproc`, so 4 modules ran at once. Beside the part single modules were compiled for the causes above; a script of that work once ran out of memory and was killed, no module of the part was.
