# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3

Commit 86de280, Linux x86_64, 1249 of 1249 files, 2026-12-23 09:19:01.

```
differs	lean/tests/elab/3554.lean	exit 1: 0a1,15 > 3554.lean:16:34-16:37: error: (deterministic) timeout, maximum number of heartbeats (100) has been reached >  > Note: Use `set_option maxHeartbeats <num>` to set the limit. 
differs	lean/tests/elab/acLt_timeout.lean	exit 1: 0a1,17 > acLt_timeout.lean:17:2-17:40: error: Tactic `simp` failed with a nested error: > (deterministic) timeout at `«Lean.Meta.acLt»`, maximum number of heartbeats (200000) has been reache
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/grind_lint_std_hashmap.lean	exit 1: 0a1,80 > grind_lint_std_hashmap.lean:7:0-7:115: error: (kernel) deterministic timeout > grind_lint_std_hashmap.lean:7:0-7:115: error: (kernel) deterministic timeout > grind_lint_std_hashmap.le
differs	lean/tests/elab/kernel_is_prop_issue.lean	exit 1: 0a1,6 > kernel_is_prop_issue.lean:188:0-188:8: error: checked setup [Issue.Owner, Issue.Owner.rec, Issue.Owner.mk]: (kernel) deterministic timeout > kernel_is_prop_issue.lean:187:0-187:11: err
differs	lean/tests/elab/uintCtors.lean	exit 1: 1,22c1 < 10 < 3 < "3" 
   1240 alike
      6 differs
      3 left-out
```

No program failed to be made, stopped or was too slow. Left out, as Lean does not compile them either: `compile/compactor_chain`, `elab_bench/cbv_arm_ldst`, `elab_bench/cbv_system_f`.

`WORST`: none seen; every file that differs is refused by wean and accepted by Lean, or fails in both. The last run of this part (5eee666) had only the IPv6 file, so the other five are new since then.

| cause | files |
|---|---|
| the kernel's work limit | `3554`, `acLt_timeout`, `grind_lint_std_hashmap`, `kernel_is_prop_issue` |
| `UInt16.toBitVec` has no native code | `uintCtors` |
| the box has no IPv6 | `async_udp_sockets` |

## 1. The kernel gives up for work that is not its own (4)

```lean
import Lean
open Lean
#eval show CoreM Unit from do
  IO.addHeartbeats 1000000000
  match (← getEnv).addDeclCore 1000000000 1000 (.thmDecl { name := `t, levelParams := [], type := mkConst ``True, value := mkConst ``True.intro }) none with
  | .ok _ => IO.println "accepted"
  | .error e => IO.println (← (e.toMessageData {}).toString)
```

- Lean: `accepted`
- wean: `(kernel) deterministic timeout`

The same with other numbers:

| heartbeats added before | limit | Lean | wean |
|---|---|---|---|
| 0 | 1000000000 | accepted | accepted |
| 0 | 10 | accepted | timeout |
| 1000000000 | 1000 | accepted | timeout |

As a user meets it, after a tactic that used up its heartbeats:

```lean
def foo : Nat → Nat
  | 0 => 0
  | n+1 => foo n + 1
set_option maxHeartbeats 100 in
theorem bar : True := by simp [show foo 1000 = 1000 from rfl]
```

- Lean: the error of `simp` only
- wean: that error, and `5:8: error: (kernel) deterministic timeout`

Lean has two counters of a thread. `g_heartbeat` of `src/runtime/alloc.cpp` counts objects made and is what `IO.getNumHeartbeats` tells. `g_heartbeat` of `src/runtime/interrupt.cpp` goes up by one at each `check_system` of the kernel, and only that one is held against the limit of `addDecl`. In `wean/Runtime/Kernel.lean`, `limitsOf` takes the first for the second, since 8f1ebf5.

The kernel's own work is measured too strictly as well. `fib 100 = 354224848179261915075` by `rfl` (as in `test/backend/elab/kernel_limit.lean`), each limit in a thread of its own:

| limit | Lean | wean |
|---|---|---|
| 100 to 5000 | timeout | timeout |
| 10000 to 200000 | added | timeout |
| 500000, 1000000 | added | added |

No limit was found at which wean adds it and Lean does not. `grind_lint_std_hashmap` and `kernel_is_prop_issue` were not cut down: they are put here by their message, `(kernel) deterministic timeout`. `#grind_lint check` on `Std.HashSet`, `Std.DHashMap`, `Std.HashMap` or `Std.ExtDHashMap` alone is alike.

## 2. `UInt16.toBitVec` has no native code (1)

```lean
#eval (3 : UInt16).toBitVec
```

- Lean: `0x0003#16`, exit 0
- wean: `Could not find native implementation of external declaration 'UInt16.toBitVec'`, exit 1

`(3 : UInt16).toFin` and `(3 : Int16).toBitVec` fail alike, as they call it. Alike with Lean: `toBitVec` of `UInt8`, `UInt32`, `UInt64`, `USize`, `Int8`, `Int32`, `ISize`; `UInt16.ofBitVec`, `UInt16.ofFin`, `UInt16.toNat` and the arithmetic of `UInt16`.

## 3. The box has no IPv6 (1)

`async_udp_sockets` differs from its expected output, not from Lean: the toolchain's own `lean` gives the same error at the same place on this box, `42:0-42:5: error: unsupported operation (error code: 97, address family not supported)`, and also ends with 1. What the test does over IPv6 was not compared.

## The box

`nproc` 4, 16087 MB, 27 minutes for the part, 27 for the setup and its checks, which served `lake` 3 of 3 and `script` 1 of 1 too. `scripts/wasm.sh wean` took 10 of these. Every step worked as written; the seed's 404 for Linux came as announced.
