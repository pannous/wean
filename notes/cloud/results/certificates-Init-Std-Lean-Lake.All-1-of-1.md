# certificates: Init Std Lean Lake.All, part 1 of 1  

By wean 1fa255a26 and lean 4.34.1, Darwin arm64, 1 processes at a time: wean 319 s lean 154 s; 1 failed. 2026-12-24 00:48:50.  

```
wean :
Lean: 1218 modules, 9420 theorems, 0 without a record, 48 s of checking
Init: 649 modules, 45719 theorems, 0 without a record, 150 s of checking
Std: 489 modules, 34856 theorems, 0 without a record, 94 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 8 s of checking
LeanIR: 1 modules, 0 theorems, 0 without a record, 0 s of checking
Leanc: 1 modules, 0 theorems, 0 without a record, 0 s of checking
LakeMain: 1 modules, 0 theorems, 0 without a record, 0 s of checking
LeanChecker: 1 modules, 4 theorems, 0 without a record, 0 s of checking
all: 2520 modules, 91554 theorems, 0 without a record, 302 s of checking
lean 4.34.1:
Lean: 1218 modules, 9420 theorems, 0 without a record, 17 s of checking
Init: 649 modules, 45719 theorems, 0 without a record, 75 s of checking
Std: 489 modules, 34856 theorems, 0 without a record, 47 s of checking
Lake: 160 modules, 1555 theorems, 0 without a record, 2 s of checking
LeanIR: 1 modules, 0 theorems, 0 without a record, 0 s of checking
Leanc: 1 modules, 0 theorems, 0 without a record, 0 s of checking
LakeMain: 1 modules, 0 theorems, 0 without a record, 0 s of checking
LeanChecker: 1 modules, 4 theorems, 0 without a record, 0 s of checking
all: 2520 modules, 91554 theorems, 0 without a record, 142 s of checking
1961 differences between the checkers
differs: Init was not the same module to #[wean , lean 4.34.1]
differs: Init.CbvSimproc was not the same module to #[wean , lean 4.34.1]
differs: Init.Data was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.BitVec was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.BitVec.Bitblast was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.BitVec.Folds was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.BitVec.Lemmas was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.ByteArray was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.ByteArray.Extra was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Char was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Char.Lemmas was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Char.Order was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Char.Ordinal was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Dyadic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Dyadic.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Dyadic.Instances was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Dyadic.Inv was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Dyadic.Round was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Float was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Float32 was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Float was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Float32 was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Format was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Format.Valid was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Operations was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Operations.OfNat was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Operations.ToNat was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Pack was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Pack.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Float.Model.Unpacked.Pack.Lemmas was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.FloatArray was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.FloatArray.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Format was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Format.Instances was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Format.Syntax was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Hashable was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Int was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Int.OfNat was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Nat was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Nat.ToString was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.OfScientific was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Ord was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Ord.BitVec was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Ord.SInt was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Ord.String was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Ord.UInt was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Random was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.BitVec was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.Char was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.Fin was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.Internal.SignedBitVec was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.SInt was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Range.Polymorphic.UInt was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Rat was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Rat.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.Rat.Lemmas was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.Bitwise was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.Float was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.Float32 was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.IntToBitVec was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.SInt.Lemmas was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Basic was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Decode was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Extra was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.FindPos was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Hashable was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Iter was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Iter.Intercalate was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Iterate was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Iterator was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Legacy was not the same module to #[wean , lean 4.34.1]
differs: Init.Data.String.Lemmas was not the same module to #[wean , lean 4.34.1]
certificates-Init-Std-Lean-Lake.All-1-of-1-wean-0.log:
2516 modules, 2516 of 2516 to check, read in 1 s
done in 307 s, 0 s of them for modules of others; 44634 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-wean-LakeMain.log:
1420 modules, 1 of 1 to check, read in 0 s
done in 2 s, 1 s of them for modules of others; 325 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-wean-Leanc.log:
651 modules, 1 of 1 to check, read in 0 s
done in 1 s, 0 s of them for modules of others; 325 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-wean-LeanChecker.log:
810 modules, 1 of 1 to check, read in 0 s
done in 2 s, 1 s of them for modules of others; 429 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-wean-LeanIR.log:
1101 modules, 1 of 1 to check, read in 0 s
done in 3 s, 2 s of them for modules of others; 325 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-lean-0.log:
2516 modules, 2516 of 2516 to check, read in 0 s
done in 149 s, 0 s of them for modules of others; 44634 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-lean-LakeMain.log:
1420 modules, 1 of 1 to check, read in 0 s
done in 0 s, 0 s of them for modules of others; 325 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-lean-Leanc.log:
651 modules, 1 of 1 to check, read in 0 s
done in 0 s, 0 s of them for modules of others; 325 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-lean-LeanChecker.log:
810 modules, 1 of 1 to check, read in 0 s
done in 0 s, 0 s of them for modules of others; 429 fingerprints
certificates-Init-Std-Lean-Lake.All-1-of-1-lean-LeanIR.log:
1101 modules, 1 of 1 to check, read in 0 s
done in 0 s, 0 s of them for modules of others; 325 fingerprints
packed:  8083628 bytes
```
