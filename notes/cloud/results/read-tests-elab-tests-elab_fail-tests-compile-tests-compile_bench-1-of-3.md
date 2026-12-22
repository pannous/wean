# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit 6317861, Linux x86_64, 1183 of 1183 files, 2026-12-22 14:07:08.

```
differs	lean/tests/compile/file_read_overflow.lean	exit 134: 0a1 > Error: the program gave the host a place outside its memory 
differs	lean/tests/compile_bench/parser.lean	exit 1: 0a1,9 > ../../src/Init/Prelude.lean:665:0: error: unexpected identifier; expected command >  > ../../src/Init/Prelude.lean:2137:0: error: unexpected identifier; expected command 
differs	lean/tests/elab/10687.lean	exit 0: 4,5d3 < tracing: foo < 5 8a7,8 
differs	lean/tests/elab/async_base_functions.lean	exit 1: 0a1,5 > PANIC at racer elab.async_base_functions:36:2: assertion violation: ( __do_lift._@.elab.async_base_functions.737594841._hygCtx._hyg.47.0 ) == 10 >  >  
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.DNS.getAddrInfo' 
differs	lean/tests/elab/async_select_socket.lean	exit 1: 1,2c1 < sending client < sending client --- 
differs	lean/tests/elab/async_surface_sleep.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_tcp_half.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/currentDir.lean	exit 1: 0a1,3 > /home/user/wean/lean/tests/elab > /home/user/wean/lean/tests/elab/.. > currentDir.lean:18:0-18:5: error: expected /home/user/wean/lean/tests, got /home/user/wean/lean/tests/elab/.. 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,10 > file_not_found.lean:48:0-48:5: error: unsupported operation (error code: 95, wASI has no rights of files) > file_not_found.lean:47:0-47:11: error: ❌️ Docstring on `#guard_msgs` do
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/grind_clean_den.lean	exit 1: 0a1,9 > grind_clean_den.lean:24:73-24:78: error: kernel type checker failed at >   IsCharP α 0 > with error message 
differs	lean/tests/elab/grind_pp_attr.lean	exit 1: 0a1,72 > @[grind =] > example := >   0 
differs	lean/tests/elab/ioNulBytes.lean	exit 1: 0a1 > ioNulBytes.lean:15:0-15:5: error: unsupported operation (error code: 95, wASI has no rights of files) 
differs	lean/tests/elab/isDefEqProjIssue.lean	exit 1: 0a1,8 > isDefEqProjIssue.lean:60:0-60:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  > - error: (deterministic) timeout at `whnf`, maximum number of heartbea
differs	lean/tests/elab/issue_14576_min.lean	exit 1: 0a1,10 > (w : W) → L (E w) w.1.1 → E w > issue_14576_min.lean:30:0-30:5: error: (kernel) invalid projection >   w✝⁷.1 
differs	lean/tests/elab/kernelMaxRecDepth.lean	exit 1: 0a1,4 > kernelMaxRecDepth.lean:25:0-25:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  > - error: (kernel) deep recursion detected, use `set_option maxRecDept
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
differs	lean/tests/elab/libuv.lean	exit 1: 0a1,5 > 0 > libuv.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/net_addr.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Net.IPv4Addr.toString' 
differs	lean/tests/elab/sharecommon.lean	exit 1: 0a1,48 > sharecommon.lean:28:0-28:5: error: check failed > sharecommon.lean:27:0-27:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/task_iterators.lean	exit 1: 0a1,31 > Values in original order: [(1, false), (2, false), (3, false)] > FAILED: Task 1 did not see Task 2 complete (suggests sequential execution) > task_iterators.lean:118:0-118:11: error: 
differs	lean/tests/elab/thunk.lean	exit 0: 1,2d0 < 1 < 2 5d2 
differs	lean/tests/elab/try_heartbeats.lean	exit 1: 0a1,23 > try_heartbeats.lean:37:0-37:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  > - error: (deterministic) timeout at `«tactic execution»`, maximum num
lacking	lean/tests/compile/compact_closure.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile/incr_cli_snapshot.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/http_server_tcp.lean	nobody provides Std.Internal.UV.TCP.Socket.new 
lacking	lean/tests/compile_bench/incr_header_load.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/watchdogRss.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/async_http_dispatch.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_hang_regressions.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_request_line.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_trailers.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/bv_arith.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_bitwise.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_rewriter.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_shift_symbolic.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_types.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_errors.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_inequality.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_parametric_struct.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_reflection_stress.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_sint.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_substructure.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_uninterpreted.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/replayConst.lean	nobody provides IO.Process.spawn 
too-slow	lean/tests/elab/sync_recursive_mutex.lean	over 120 s 
   1134 alike
     24 differs
     23 lacking
      1 left-out
      1 too-slow
```

## The causes

| cause | files |  
|---|---|  
| no process is started | 16 |  
| nothing of libuv | 12 |  
| `dbg_trace` goes past the redirected stderr | 3 |  
| heartbeats are not counted | 3 |  
| tasks run one after another | 3 |  
| no access rights of files | 2 |  
| one each: a free variable in two objects, the kernel's recursion limit, `shareCommon`, the current folder, a read too big for memory, the start of a program that uses `Lean`, the 32-bit word, `Lean.CompactedRegion.save` missing (`compact_closure.lean`), a name in a message | 9 |  

## Verdicts

No case was seen where wean accepts a false declaration. Two of its kernel's answers differ from Lean's:

**Refused by wean, accepted by Lean: one free variable in two objects is two locals.** `grind_clean_den.lean`, "application type mismatch: argument has type `Field α`, expected `Field α`".

```lean
import Lean
open Lean Meta
run_meta
  withLocalDeclD `a (.const ``Nat []) fun a => do
    let copy := Expr.fvar ⟨a.fvarId!.name⟩  -- the same free variable, in another object
    let same := Kernel.isDefEq (← getEnv) (← getLCtx) a copy
    logInfo m!"{a == copy} {same.toOption}"
```

wean: `true some (false)`. Lean: `true some (true)`. `termOf` (`wean/Kernel/Environment.lean`) keeps what it has read by the pointer of the expression, and `localFor` makes a new local without asking whether the `FVarId` is already in `locals`. Every question with a context is concerned: `Kernel.isDefEq`, `Kernel.whnf`, `Kernel.check`. As a user meets it (with the variables written as binders of the example itself the test's own example passes):

```lean
open Std Lean.Grind
variable {α : Type} [Field α] [LE α] [LT α] [LawfulOrderLT α] [IsLinearOrder α] [OrderedRing α]
example (a b : α) (h : a < b / (3/2)) : 3 * a < 2*b := by grind
```

wean: `kernel type checker failed at IsCharP α 0`. Lean: no message.

**Accepted by wean, refused by Lean: only by a limit.** `kernelMaxRecDepth.lean`: under `maxRecDepth 256` Lean's kernel refuses `Nat.succ` nested 8000 deep with `(kernel) deep recursion detected`, wean's adds it. The declaration is true, and Lean accepts it with a higher limit. `elaboratorAdd` (`wean/Runtime/Kernel.lean`) takes `_mostHeartbeats` and `_deepest` and uses neither. `kernel_maxheartbeats.lean` is the same for heartbeats: both refuse, Lean with `(kernel) deterministic timeout`, wean with `declaration type mismatch`.

## The other causes, smallest reproducers

Each is what `data/lean/wean/bin/lean` and Lean 4.34.1 say of the file.

**No process is started** (`IO.Process.spawn`: the `bv_decide` tests, and the tests that call `lean`).

```lean
#eval IO.Process.spawn { cmd := "true" } >>= (·.wait)
```
wean: `Could not find native implementation of external declaration 'IO.Process.spawn'`. Lean: `0`.

**Nothing of libuv** (`Std.Internal.UV.*`: timers, TCP, DNS; `Std.Net.IPv4Addr.toString` too).

```lean
import Std.Async.Timer
#eval (do Std.Async.sleep 10; IO.println "slept" : Std.Async.Async Unit).block
```
wean: `nobody provides Std.Internal.UV.Timer.mk`. Lean: `slept`.

**`dbg_trace` goes past the redirected stderr** (`10687.lean`, `grind_pp_attr.lean`, `thunk.lean`), so `#guard_msgs` does not see it and it comes out before the messages of earlier commands.

```lean
import Lean
/-- info: seen -/
#guard_msgs in
run_cmd dbg_trace "seen"
```
wean: prints `seen`, then the docstring does not match. Lean: no message.

**Heartbeats are not counted** (`isDefEqProjIssue.lean`, `kernel_maxheartbeats.lean`, `try_heartbeats.lean`): `lean_io_get_num_heartbeats` always gives 0, so `maxHeartbeats` stops nothing.

```lean
def f : Nat → Nat | 0 => 0 | n+1 => f n + 1
set_option maxHeartbeats 1 in
example : f 50 = 50 := by simp [f]
```
wean: accepted. Lean: `(deterministic) timeout at isDefEq, maximum number of heartbeats (1) has been reached`.

**Tasks run one after another**, a sleeping one holds up the rest (`async_base_functions.lean`, `task_iterators.lean`; `sync_recursive_mutex.lean` never ends, as one task sleeps in a loop until another sets a reference).

```lean
def race : IO Unit := do
  let r ← IO.mkRef #[]
  let a ← IO.asTask (do IO.sleep 400; r.modify (·.push "slow"))
  let b ← IO.asTask (do IO.sleep 50; r.modify (·.push "fast"))
  let first ← IO.waitAny [a.map fun _ => "slow", b.map fun _ => "fast"]
  IO.println s!"first {first}"
  discard <| IO.wait a; discard <| IO.wait b
  IO.println s!"{← r.get}"
#eval race
```
wean: `first slow`, `#[slow, fast]`. Lean: `first fast`, `#[fast, slow]`.

**No access rights of files** (`file_not_found.lean`, `ioNulBytes.lean`).

```lean
#eval do
  let (_, path) ← IO.FS.createTempFile
  IO.setAccessRights path { user := { read := true } }
  IO.println "set"
```
wean: `unsupported operation (error code: 95, wASI has no rights of files)`. Lean: `set`.

**`shareCommon` shares nothing** (`sharecommon.lean`), as `wean/Runtime/World.lean` says of itself.

```lean
import Lean
unsafe def go : IO Unit := do
  let n ← IO.mkRef 1000
  let a := toString (← n.get); let b := toString (← n.get)
  let (a, b) := (ShareCommon.shareCommon' (a, b))
  IO.println (ptrAddrUnsafe a == ptrAddrUnsafe b)
#eval go
```
wean: `false`. Lean: `true`.

**The current folder is not normalized** (`currentDir.lean`).

```lean
#eval do
  let here ← IO.Process.getCurrentDir
  IO.Process.setCurrentDir ".."
  let there ← IO.Process.getCurrentDir
  IO.Process.setCurrentDir here
  IO.println there
```
wean: `/home/user/wean/..`. Lean: `/home/user`.

**A read too big for memory stops the program** (`file_read_overflow.lean`).

```lean
def two : IO Unit := do
  let (h, _) ← IO.FS.createTempFile
  try discard <| h.read ((0 : USize) - 1); IO.println "read"
  catch e => IO.println s!"caught {e}"
#eval two
```
wean: `Error: the program gave the host a place outside its memory`. Lean: `caught resource exhausted (error code: 12, not enough memory)`.

**A program that uses `Lean` starts only the modules it imports** (`compile_bench/parser.lean`): `import Lean.Parser.Module` alone does not know `grind_pattern`, whose parser is in `Lean.Meta.Tactic.Grind.Parser`. With `import Lean` the same program reads `Init/Prelude.lean` without an error. Lean's compiler calls `lean_initialize` for such a program (`src/Lean/Compiler/LCNF/EmitC.lean:1019`).

**The word has 32 bits** (`float_conversions.lean`): `#eval (4000000000 : Float).toISize` gives `2147483647`, Lean's 64-bit build `4000000000`. The test itself assumes 64 bits here.

**Only in form** (`issue_14576_min.lean`): the same refusal, but the message names the local `w✝⁷.1` where Lean writes `w.1`.

## The box

nproc 4, 16 GB of memory, 22 minutes for the part, 2 for `scripts/wasm.sh wean`. Every step of the note worked as written, the seed's 404 for a Linux archive foretold. `RUNNERS` was 3, but the comparison of `read` does not look at it: `AT_ONCE` is `nproc`, so 4 ran at once.

Lean 4.34.1 itself was run on the 41 files of `tests/elab` that are not alike. Two fail there too, by the box: `async_dns.lean` (no name server) and the second half of `file_not_found.lean` (root may write a read-only file). These say nothing against wean until they are run elsewhere.
