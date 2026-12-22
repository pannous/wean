# read: tests/elab_bench tests/server_interactive, part 1 of 1

Commit af1525d, Linux x86_64, 200 of 200 files, 2026-12-22 18:15:12.

```
too-slow	lean/tests/elab_bench/bv_decide_mul.lean	over 120 s 
too-slow	lean/tests/elab_bench/cbv_aes.lean	over 120 s 
    192 alike
      6 left-out
      2 too-slow
```

`WORST`: none. No answer differs: all 150 files of `tests/server_interactive` are alike, and all of `tests/elab_bench` but the six left out and the two below. Those two passed the limit of 120 s; run again to their end, both together on the box, they answer as Lean does (exit 0, no output), so the difference is time alone:

| file | Lean | wean | where the time goes |
|---|---|---|---|
| `bv_decide_mul.lean` | 6.1 s | 139 s | evaluation of the reflection term, not the solver (by the smaller case below) |
| `cbv_aes.lean` | 6.0 s | 149 s | the kernel's check of the proof (by the smaller case below) |

Times are single runs, some of wean's with others beside them, so they are good to about a fourth.

### `bv_decide`: the reflection term

```lean
import Std.Tactic.BVDecide
set_option trace.profiler true
set_option trace.profiler.threshold 200
theorem t : ∀ (X C1 C2 : BitVec 8), (X * C1) <<< C2 = X * (C1 <<< C2) := by
  intros
  bv_decide
```

| step | Lean | wean |
|---|---|---|
| Running SAT solver | 0.46 s | 0.41 s |
| Compiling and evaluating reflection proof term | 0.31 s | 20.4 s |

The whole file by width, Lean and wean: 5 bits 0.4 and 3.2 s, 6 bits 0.5 and 4.4 s, 7 bits 0.6 and 8.5 s, 10 bits (the test) 6.1 and 139 s. Lean's profiler names 0.19 s of its step as `interpretation of t._native.bv_decide.decl_1_5`: the run of the checker of the solver's certificate. Whether wean interprets there what Lean runs compiled was not looked into.

### `decide_cbv`: the kernel

`cbv_aes.lean` with its last theorem replaced by the key expansion alone:

```lean
set_option trace.profiler true in
theorem t : (AESArm.KeyExpansion (Param := AESArm.AES128KBR) AESSpecTest.key).length = 44 := by decide_cbv
```

| step | Lean | wean |
|---|---|---|
| `decide_cbv` | 0.61 s | 1.31 s |
| `[Kernel] typechecking declarations [AESSpecTest.t]` | 0.34 s | 19.6 s |

Not cut down further: what is smaller does not show the factor of 57. `AESArm.sbox 0x12#8 ≠ 0#8` takes the kernel 0.03 and 0.11 s, `InitKey` alone 0.03 and 0.12 s, and the same recursion over a list without the S-box

```lean
def g (i : Nat) (l : List (BitVec 32)) : List (BitVec 32) :=
  if h : 44 ≤ i then l
  else g (i + 1) (l ++ [(l.getD (i - 1) 0#32) ^^^ (l.getD (i - 4) 0#32)])
termination_by 44 - i
theorem t : (g 4 [1#32, 2#32, 3#32, 4#32]).length = 44 := by decide_cbv
```

0.09 and 0.22 s; with 84 in place of 44 0.16 and 0.43 s, with 164 0.40 and 1.51 s. So neither the recursion nor the length is the cause; what `KeyExpansion_helper` has besides is `SubWord (RotWord …)`, with `match_bv` and `h ▸ extractLsb …`, which was not tried by itself.

### Seen beside it

`-Dprofiler=true` prints nothing in wean, where Lean prints its times (`def f := 1` with `-Dprofiler.threshold=1`: 21 lines against 0). `wean/Runtime/World.lean` says so on purpose. `trace.profiler` works.

## The box

4 cores, 16 GB, no swap; the setup is that of the part `lake` 2 of 3 on the same box. The part took 16 minutes, the reproducers 5. Every step worked as written.
