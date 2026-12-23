# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3

Commit 86de280, Linux x86_64, 1249 of 1249 files, 2026-12-23 09:18:01.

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

`WORST`: none seen, no case where wean accepts what Lean refuses.  

## Cause 1: the kernel's limit counts the thread's allocations  

`3554`, `acLt_timeout`, `grind_lint_std_hashmap`, `kernel_is_prop_issue`: wean refuses with `(kernel) deterministic timeout` what Lean accepts. All four came with 8f1ebf5: they were alike in the last run (5eee666).  

Lean has two counters, both a thread's own. `IO.getNumHeartbeats` and `IO.addHeartbeats` use the one of `lean/src/runtime/alloc.cpp`, which counts allocations. The kernel's limit is compared with the one of `lean/src/runtime/interrupt.cpp`, which only `check_heartbeat` raises, by one for each call of the kernel's `check_system`; no work of the elaborator is in it. `limitsOf` in `wean/Runtime/Kernel.lean` compares with the allocations: `mostHeartbeats.toNat - before` is 0 once the thread has made more objects than the limit, and then every declaration is refused, whatever its proof.  

```lean
import Lean
open Lean Elab Command
run_cmd liftCoreM do
  IO.addHeartbeats 1000000000
  match (← getEnv).toKernelEnv.addDeclCore 200000000 1000 (.thmDecl {
      name := `t, levelParams := [], type := mkConst ``True, value := mkConst ``True.intro }) none with
  | .ok _ => IO.println "accepted"
  | .error e => IO.println s!"refused: {← (e.toMessageData {}).toString}"
```

- Lean: `accepted`  
- wean: `refused: (kernel) deterministic timeout`  

It shows in two ways:  

- A long command that adds many declarations (`grind_lint_std_hashmap`): the elaborator begins its count anew for each, the kernel does not, so from some point on every sound declaration of the command is refused, 26 there.  
- A proof whose elaboration ran out of heartbeats (`3554`, `acLt_timeout`): the theorem is to be added with `sorry`, wean refuses that as well:  

```lean
def foo : Nat → Nat
| 0 => 0
| n+1 => foo n + 1

set_option maxHeartbeats 100 in
theorem bar : True := by
  have : foo 1000 = 1000 := rfl
  trivial
#print axioms bar
```

- Lean: the timeout at `7:28`, then `'bar' depends on axioms: [sorryAx]`  
- wean: the timeout at `7:28`, then `6:8: error: (kernel) deterministic timeout`, then `'bar' does not depend on any axioms`  

## Cause 2: a task begins with the heartbeats of who started it  

`kernel_is_prop_issue` checks in a task of its own with a limit of 1800000, and is refused there too. `withOwnState` in `wean/Runtime/Task.lean` restores the count after the task, but does not set it to 0 before.  

```lean
import Lean
open Lean
def try_ (env : Environment) (limit : Nat) := (env.toKernelEnv.addDeclCore limit.toUSize 1000 (.thmDecl {
      name := `t, levelParams := [], type := mkConst ``True, value := mkConst ``True.intro }) none).toBool
run_cmd Elab.Command.liftCoreM do
  let env ← getEnv
  IO.addHeartbeats 5000000
  let direct := try_ env 1800000
  let inTask := (Task.spawn (fun _ => try_ env 1800000) .dedicated).get
  let beats := (Task.spawn (fun _ => unsafe unsafeBaseIO IO.getNumHeartbeats) .dedicated).get
  IO.println s!"direct {direct}, in a task {inTask}, a task begins over 5000000: {decide (beats ≥ 5000000)}"
```

- Lean: `direct true, in a task true, a task begins over 5000000: false`  
- wean: `direct false, in a task false, a task begins over 5000000: true`  

## Cause 3: `UInt16.toBitVec` is not provided to the interpreter  

`uintCtors`. The other widths and `USize` are.  

```lean
#eval "before"
#eval (3 : UInt16).toBitVec
```

- Lean: `"before"`, `0x0003#16`, exit 0  
- wean: only `Could not find native implementation of external declaration 'UInt16.toBitVec'`: the whole run ends with it, and the answer of the `#eval` before it is lost  

The same by `(3 : UInt16).toFin` and `(3 : Int16).toBitVec`.  

Alike with Lean: `toBitVec` of `UInt8`, `UInt32`, `UInt64`, `USize`, `Int8`, `Int32`, `ISize`; `UInt16.ofBitVec`, `UInt16.ofFin`, `UInt16.toNat` and the arithmetic of `UInt16`.  

## Cause 4: the box has no IPv6  

`async_udp_sockets` differs from its expected output, not from Lean: the toolchain's own `lean` gives the same error at the same place here and ends with 1 too.  

## Left out  

Lean does not compile them either: `compile/compactor_chain`, `elab_bench/cbv_arm_ldst`, `elab_bench/cbv_system_f`.  

## The box  

`nproc` 4, 16 GB, 22 minutes for the part, 17 for the setup and the checks, all of them as expected. Every step worked as written. `RUNNERS` was 3 but has no effect on `read`: `test/backend/compare.sh` reads `AT_ONCE`, which was `nproc`.  

A second box ran `read` 3 of 3, `lake` 3 of 3 and `script` 1 of 1 at the same commit: the same counts and the same files.  

Tried again with wean built at 038737e: `3554`, `acLt_timeout`, `grind_lint_std_hashmap`, `kernel_is_prop_issue` and `uintCtors` are all alike; only the file that needs IPv6 is left. The rest of the part was not run again.  
