# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 3 of 3

Commit 6317861, Linux x86_64, 1183 of 1183 files, 2026-12-22 14:04:37.

```
differs	lean/tests/elab/2672.lean	exit 1: 0a1,5 > 2672.lean:16:11-16:56: error: (kernel) kernel type checker does not support meta variables > 2672.lean:15:0-15:11: error: ❌️ Docstring on `#guard_msgs` does not match generated mes
differs	lean/tests/elab/3554.lean	exit 1: 0a1,13 > 3554.lean:16:34-16:37: error: maximum recursion depth has been reached > use `set_option maxRecDepth <num>` to increase limit > use `set_option diagnostics true` to get diagnostic inf
differs	lean/tests/elab/IO_test.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'IO.Process.spawn' 
differs	lean/tests/elab/ack.lean	exit 1: 0a1,82 > [simp] Diagnostics >   [simp] used theorems (max: 57, num: 1): >     [simp] ack.eq_3 ↦ 57 
differs	lean/tests/elab/async_tcp_fname_errors.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.UDP.Socket.new' 
differs	lean/tests/elab/emptyEnvVar.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'IO.Process.spawn' 
differs	lean/tests/elab/grind_10489.lean	exit 1: 0a1,27 > grind_10489.lean:14:42-14:47: error: kernel type checker failed at >   IsCharP α 0 > with error message 
differs	lean/tests/elab/guard_msgs.lean	exit 1: 0a1,11 > PANIC at _private.elab.guard_msgs.0._eval elab.guard_msgs:415:9: test panic > PANIC at _private.elab.guard_msgs.0._eval elab.guard_msgs:430:9: this message should not appear > guard_m
differs	lean/tests/elab/importStructure.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'IO.Process.spawn' 
differs	lean/tests/elab/issue_14576.lean	exit 1: 0a1,7 > issue_14576.lean:63:0-63:5: error: (kernel) invalid projection >   w✝⁷.1 > issue_14576.lean:62:0-62:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: 
differs	lean/tests/elab/kernel1.lean	exit 1: 0a1,25 > kernel1.lean:39:0-39:5: error: (kernel) compiled code is not run: Lean.reduceBool, Lean.reduceNat > kernel1.lean:38:0-38:11: error: ❌️ Docstring on `#guard_msgs` does not match ge
differs	lean/tests/elab/kernelInterrupt.lean	exit 1: 0a1,7 > PANIC at _private.elab.kernelInterrupt.0._eval elab.kernelInterrupt:26:2: assertion violation: t.get matches .error .interrupted >  > kernelInterrupt.lean:11:0-11:5: error: unknown goa
differs	lean/tests/elab/kernel_is_prop_issue.lean	exit 1: 0a1,7 > kernel_is_prop_issue.lean:188:0-188:8: error: eager-projection-seed: (kernel) type expected >   Owner gateWitness > kernel_is_prop_issue.lean:187:0-187:11: error: ❌️ Docstring on `
differs	lean/tests/elab/never_extract.lean	exit 1: 0a1,18 > 1 > 1 > hello 
differs	lean/tests/elab/sint_div_overflow.lean	exit 0: 5c5 < -9223372036854775808 --- > -2147483648 
differs	lean/tests/elab/st_test.lean	exit 1: 0a1,7 > true > true > st_test.lean:17:0-17:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: 
differs	lean/tests/elab/taskState.lean	exit 1: 0a1 > taskState.lean:25:0-25:5: error: p1: expected 'running', got 'waiting' 
lacking	lean/tests/compile_bench/http_server.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/compile_bench/server_startup.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/5674.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/async_cancellation_reasons.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_body_framing.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_expect.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz_random.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_keepalive.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_request_headers.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/bv_bitblast_stress.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_counterexample.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_enum_universe.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_shift_error.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_solver_modes.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_enums.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_shift.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_uint.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_will_overflow.lean	nobody provides IO.Process.spawn 
too-slow	lean/tests/elab/acLt_timeout.lean	over 120 s 
too-slow	lean/tests/elab/versoDocCustomRendererNonModule.lean	over 120 s 
too-slow	lean/tests/elab_fail/tcloop.lean	over 120 s 
   1143 alike
     18 differs
     18 lacking
      1 left-out
      3 too-slow
```

`main` at 7dc2d24, seed wean-seed-2026-12-22-6a13426f, Lean 4.34.1, wasmtime 51.0.2. The checks of section 2 gave the answers it asks for.

## By cause

All 39 files that are not alike, 16 causes. No row shows a false theorem accepted. wean does go on where Lean stops: a set cancel token and the heartbeat limits are ignored (3 and 12).

| | cause | files |
|---|---|---|
| 1 | `IO.Process.spawn` is missing | 14: `server_startup`, `5674`, nine `bv_*`, `IO_test`, `emptyEnvVar`, `importStructure` |
| 2 | `Std.Internal.UV.Timer.mk` is missing | 7: `http_server`, six `async_*` |
| 3 | heartbeats are not counted | 4: `3554`, `acLt_timeout`, `versoDocCustomRendererNonModule`, `tcloop` |
| 4 | panics and `dbg_trace` pass a redirected stderr | 2: `guard_msgs`, `never_extract` |
| 5 | the kernel takes one free variable for two | 1: `grind_10489` |
| 6 | two references of equal content are called the same | 1: `st_test` |
| 7 | the kernel refuses terms with metavariables | 1: `2672` |
| 8 | the kernel counts no unfolded declarations for `diagnostics` | 1: `ack` |
| 9 | `Lean.reduceBool` and `Lean.reduceNat` are refused | 1: `kernel1` |
| 10 | `ISize` and `USize` have 32 bits | 1: `sint_div_overflow` |
| 11 | a promise not resolved is `waiting`, not `running` | 1: `taskState` |
| 12 | the kernel ignores the cancel token | 1: `kernelInterrupt` |
| 13 | `Std.Internal.UV.TCP.Socket.new` is missing | 1: `async_tcp_fname_errors` |
| 14 | `Std.Internal.UV.UDP.Socket.new` is missing | 1: `async_udp_sockets` |
| 15 | a kernel error renames a variable: `w✝⁷` for `w` | 1: `issue_14576` |
| 16 | "type expected" names the term, not its type | 1: `kernel_is_prop_issue` |

## The smallest reproducers

Each was run by both commands, as `lean <file>`. The places in wean's source come from reading it; no fix was tried.

### 1. `IO.Process.spawn`

```lean
#eval do let c ← IO.Process.output {cmd := "echo", args := #["hi"]}; IO.print c.stdout
```

Lean: `hi`. wean: `Could not find native implementation of external declaration 'IO.Process.spawn'`, exit 1.

### 2, 13, 14. libuv

```lean
import Std.Internal.UV.Timer
#eval show IO Unit from do let _ ← Std.Internal.UV.Timer.mk 1 false; IO.println "made"
```

Lean: `made`. wean: `Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk'`, exit 1. The same with `Std.Internal.UV.TCP` and `TCP.Socket.new`, and with `Std.Internal.UV.UDP` and `UDP.Socket.new`.

### 3. Heartbeats

`IO.getNumHeartbeats` always gives 0 (`wean/Runtime/World.lean:105`), so no `maxHeartbeats` ever ends anything. The three files over 120 s wait for that limit; Lean answers `acLt_timeout` in 6 s and the verso file in 1.5 s.

```lean
#eval show IO Unit from do
  let before ← IO.getNumHeartbeats
  let made := (List.range 1000).map (· + 1)
  IO.println made.length
  let after ← IO.getNumHeartbeats
  IO.println (if after > before then "counted" else "not counted")
```

Lean: `1000`, `counted`. wean: `1000`, `not counted`.

With `tcloop.lean` after `set_option synthInstance.maxHeartbeats 100`, Lean ends with exit 1; wean was stopped after 50 s.

### 4. Panics and `dbg_trace`

```lean
/--
info: oh
---
info: 5
-/
#guard_msgs in
#eval (dbg_trace "oh"; 5 : Nat)
```

Lean: nothing, exit 0. wean: `oh` on the real stderr, then `Docstring on #guard_msgs does not match`, exit 1.

```lean
#eval show IO Unit from do
  let caught ← IO.mkRef { : IO.FS.Stream.Buffer }
  let old ← IO.setStderr (.ofBuffer caught)
  let n : Nat := panic! "oh"
  if n = 1 then IO.println "one"
  discard <| IO.setStderr old
  IO.println (if (← caught.get).data.size > 0 then "caught" else "not caught")
```

Lean (`LEAN_BACKTRACE=0`): `caught`. wean: `PANIC at … oh`, `not caught`.

### 5. One free variable taken for two: Lean's kernel accepts, wean's refuses

```lean
import Lean
open Lean Meta
#eval show MetaM Unit from
  withLocalDeclD `α (mkSort 1) fun α =>
  withLocalDeclD `a (mkFVar ⟨α.fvarId!.name⟩) fun a => do
    let e := mkApp2 (mkConst ``id [1]) α a
    logInfo (← ofExceptKernelException (Kernel.check (← getEnv) (← getLCtx) e))
```

Lean: `α`. wean: `(kernel) application type mismatch`, `argument has type α but function has type α → α`.

`termOf` (`wean/Kernel/Environment.lean`) knows an expression by its place in memory only, and `localFor` makes a new local each time it is called, without looking for the `FVarId` in `locals`. A second `Expr` object of the same variable so becomes another variable. `Kernel.isDefEq` of `n` and a second `mkFVar` of the same id also says `true` in Lean and `false` in wean. Declarations have no free variables, so `addDecl` is not touched, but `Kernel.check`, `whnf` and `isDefEq` in a context are.

### 6. `ST.Ref.ptrEq`

```lean
#eval show IO Unit from do
  let one ← IO.mkRef 0
  let two ← IO.mkRef 0
  IO.println (← one.ptrEq two)
```

Lean: `false`. wean: `true`. `referencesShare` (`wean/Runtime/Task.lean:41`) compares what the references hold; Lean compares the references (`lean/src/runtime/io.cpp:1542`).

### 7. Metavariables

```lean
import Lean
open Lean Elab Term
elab "whnf% " t:term : term => do
  let e ← elabTermAndSynthesize t none
  logInfo (← ofExceptKernelException (Kernel.whnf (← getEnv) (← getLCtx) e))
  return e
#check whnf% (@id _)
```

Lean: `fun a => a`, `id : ?m.1 → ?m.1`. wean: `(kernel) kernel type checker does not support meta variables`, exit 1.

### 8. The kernel's diagnostics

```lean
def f : Nat → Nat := fun n => n
set_option diagnostics true
set_option diagnostics.threshold 0
theorem t : f 1 = 1 := by decide +kernel
```

Lean ends with `[kernel] unfolded declarations (max: 2, num: 12)` and its twelve lines. wean has all the other parts and not this one.

### 9. `Lean.reduceBool`

```lean
def yes : Bool := true
theorem t : Lean.reduceBool yes = true := rfl
```

Lean: accepted, with a warning of deprecation. wean: `(kernel) compiled code is not run: Lean.reduceBool, Lean.reduceNat`. `by native_decide` is accepted by both.

### 10. The width of `ISize`

```lean
#eval System.Platform.numBits
#eval ISize.minValue
```

Lean: `64`, `-9223372036854775808`. wean: `32`, `-2147483648`.

### 11. The state of a promise

```lean
#eval show IO Unit from do
  let promise : IO.Promise Unit ← IO.Promise.new
  IO.println (← IO.getTaskState promise.result?)
  promise.resolve ()
```

Lean: `running`. wean: `waiting`. A task of priority `dedicated` that sleeps is also `running` in Lean and `waiting` in wean.

### 12. The cancel token

```lean
import Lean
open Lean
#eval show CoreM Unit from do
  let stop ← IO.CancelToken.new
  stop.set
  let made := (← getEnv).addDeclCore 1000 0 (.axiomDecl { name := `x, levelParams := [], type := mkConst `Nat, isUnsafe := false }) stop
  IO.println (match made with | .error .interrupted => "interrupted" | .error _ => "another error" | .ok _ => "added")
```

Lean: `interrupted`. wean: `added`. `add` and `elaboratorAdd` (`wean/Runtime/Kernel.lean:25`, `:34`) use neither the token nor the limits of heartbeats and depth.

### 15. A renamed variable in an error

```lean
import Lean
open Lean
structure C where b : Bool
inductive W where | mk (n : Nat)
inductive L (α : Type) (b : Bool) : Type where | mk
#eval show CoreM Unit from do
  let w := mkBVar 0
  let l := mkApp2 (mkConst ``L) (mkApp (mkConst `E) w) (mkProj ``C 0 (mkProj ``C 0 w))
  let mkCtor := mkForall `w .default (mkConst ``W) (mkForall `l .default l (mkApp (mkConst `E) (mkBVar 1)))
  addDecl (.inductDecl [] 1 [{ name := `E, type := mkForall `w .default (mkConst ``W) (mkSort 1), ctors := [{ name := `E.mk, type := mkCtor }] }] false)
```

Both refuse with `(kernel) invalid projection`. Lean: `w.1`. wean: `w✝⁷.1`.

### 16. What "type expected" names

```lean
import Lean
open Lean Meta
axiom Stuck : Type 1
#eval show MetaM Unit from
  withLocalDeclD `T (mkConst ``Stuck) fun T => withLocalDeclD `x T fun x => withLocalDeclD `y T fun y => do
    IO.println s!"{(← ofExceptKernelException (Kernel.isDefEq (← getEnv) (← getLCtx) x y))}"
```

Both refuse with `(kernel) type expected`. Lean: `Stuck`. wean: `T`. Lean's `is_prop` names the type it found (`lean/src/kernel/type_checker.cpp:384`).

## The box

4 cores, 16 GB of memory, 25 minutes: 5 for the setup and the checks, 20 for the part. Every step of the note worked as written. The reproducers were tried on the same box while the part ran; of the three files over 120 s none is slow for that reason, as all three wait for a heartbeat limit.
