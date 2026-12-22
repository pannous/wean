# library: Init Std Lean lake/Lake, part 2 of 3

Commit 5eee666, Linux x86_64, 837 of 837 files, 2026-12-22 22:36:24.

```
same-content	lean/src/Init/Data/Range/Polymorphic/SInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    836 alike
      1 same-content
```

No module failed, stopped or was too slow, and none has other content than Lean's. This job compares files, so it is no test of refusals. Of the eight modules that differed in this part at commit 1fe84f5, seven are now alike byte for byte, and the eighth has the same `.ir` as Lean: the literals from 2^32 on.

## The cause

| cause | module | what differs |
|---|---|---|
| two equal big numbers become one | `Init.Data.Range.Polymorphic.SInt` | `.olean.private`, in sharing only |

The toolchain's `lean`, with the options of `test/backend/compare.sh`, gives the shipped files byte for byte; wean gives the same other file each time: 1086488 bytes against Lean's 1086544, 32316 objects against 32318. The other five files of the module are alike.

First object that differs: number 15035 of the file, at byte 504600. In Lean's it is an expression made of the literal 9223372036854775808 that stands in the `.olean`, a second one beside that made of the file's own literal at byte 504400. In wean's all terms that use either name the one of the file's own.

## The smallest reproducer

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` has 11936 bytes, wean's 11736; `test/backend/same_content.py` finds the same content in both.

## The box

`nproc` 4, 16 GB of memory, 17 minutes for the part and 12 for the setup with its checks, of which `scripts/wasm.sh wean` takes 8. Every step worked as written. The two checks before the part ran side by side, each with its own `--results`. `RUNNERS` has no effect on `library`: `test/backend/compare.sh` takes `AT_ONCE`, else `nproc`.
