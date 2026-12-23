# library: Init Std Lean lake/Lake, part 2 of 3

Commit 475a61d, Linux x86_64, 837 of 837 files, 2026-12-23 20:53:32.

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

wean's `.olean.private` has 1086488 bytes against the 1086544 Lean ships; the other five files of the module are alike. The first object that differs is at byte 504600: in Lean's file an expression that is a literal, in wean's already the application that follows. (Which literal was not read again: the run at commit 5eee666 found a second 9223372036854775808, where wean uses one for all. The sizes and the place are the same in this run.)

## The smallest reproducer

```lean
theorem a : Int64.minValue.toBitVec = ((2 ^ (64 - 1) : Nat) : BitVec 64) := by simp
```

Lean's `.olean` has 11936 bytes, wean's 11736; `test/backend/same_content.py` finds the same content in both.

## The box

`nproc` 4, 16 GB of memory, 12 minutes with 3 runners, on the box and the setup of `read` part 2 of 3, after it. Every step worked as written.
