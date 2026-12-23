# library: Init Std Lean lake/Lake, part 2 of 3

Commit 1cee4f6, Linux x86_64, 837 of 837 files, 2026-12-23 16:16:43.

```
same-content	lean/src/Init/Data/Range/Polymorphic/SInt.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    836 alike
      1 same-content
```

No module failed, stopped or was too slow, and none has other content than Lean's. This job compares files, so it is no test of refusals.

## The cause

| cause | module | what differs |
|---|---|---|
| two equal big numbers become one | `Init.Data.Range.Polymorphic.SInt` | `.olean.private`, in sharing only |

The toolchain's `lean`, with the options of `test/backend/compare.sh`, gives the shipped files byte for byte; wean's `.olean.private` has 1086488 bytes against Lean's 1086544. The other five files of the module are alike.

First object that differs: the one at byte 504600 of the file. In Lean's it is an expression made of a second literal 9223372036854775808, which stands in the `.olean`, beside the one made of the file's own literal. In wean's all terms that use either name the one of the file's own. (What the object holds was read in the run at commit 5eee666; the sizes and the place are the same in this one.)

## The smallest reproducer

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` has 11936 bytes, wean's 11736; `test/backend/same_content.py` finds the same content in both.

## The box

`nproc` 4, 16 GB of memory, 12 minutes with 4 runners, on the box and the setup of `read` part 2 of 3, after it. Every step worked as written.
