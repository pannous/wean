# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 6317861, Linux x86_64, 1183 of 1183 files, 2026-12-22 14:02:12.

```
differs	lean/tests/compile/compact_closure_cross.lean	exit 1: 1,2c1,2 < cross 7 < cross 99 --- 
differs	lean/tests/elab/KyleAlg.lean	exit 0: 1,7c1,7 < 31 < 38 < 45 
differs	lean/tests/elab/Process.lean	exit 1: 1,12c1 < 1 < 0 < "ho!\n" 
differs	lean/tests/elab/async_select_timer.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_systems_info.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.System.uptime' 
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/dbgMacros.lean	exit 0: 1a2,4 > PANIC at g elab.dbgMacros:10:14: unreachable code has been reached > PANIC at h elab.dbgMacros:16:0: assertion violation: x != 0 > f2, x: 10 
differs	lean/tests/elab/decideNative.lean	exit 1: 0a1,6 > step > output:  > decideNative.lean:39:0-39:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: 
differs	lean/tests/elab/doNotation2.lean	exit 1: 0a1,32 > >>> xs: [1, 2, 3] > >>> xs: [10] > >> x: 1 
differs	lean/tests/elab/doNotation5.lean	exit 1: 0a1,14 > nat exception 1010 > string exception balance is zero > (Except.ok (Except.ok 1010), 1000) 
differs	lean/tests/elab/docstringRewrites.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'IO.Process.spawn' 
differs	lean/tests/elab/eval.lean	exit 1: 0a1,40 > (_ + 1, _ + 1) > (_ + 1, _ + 1) > (_, 0) 
differs	lean/tests/elab/handleLocking.lean	exit 1: 0a1,15 > handleLocking.lean:21:0-21:5: error: unsupported operation (error code: 95, wASI has no locks of files) > handleLocking.lean:20:0-20:11: error: ❌️ Docstring on `#guard_msgs` does 
differs	lean/tests/elab/json.lean	exit 0: 0a1,9 > 0.000000 > 0.000000 > 1.000000 
differs	lean/tests/elab/nat_size_limit.lean	exit 1: 0a1,19 > 340282366920938463463374607431768211456 > nat_size_limit.lean:28:0-28:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/networkInterfaces.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Net.interfaceAddresses' 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/ptrAddr.lean	exit 1: 0a1,9 > >> 309045912 > >> (1, 2) == (1, 2) > 0 
differs	lean/tests/elab/sharecommon_mpz.lean	exit 1: 0a1,9 > 1000000000000000000000000001 > 1000000000000000000000000001 > false 
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,27 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
differs	lean/tests/elab/sym_arith_reify.lean	exit 1: 0a1,32 > some (Lean.Grind.CommRing.Expr.sub >   (Lean.Grind.CommRing.Expr.add >     (Lean.Grind.CommRing.Expr.var 0) 
lacking	lean/tests/compile/incr_header_mismatch.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/incr_header_save.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/5664.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/6043.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/async_cancellation.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_body.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz_limits.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_response_framing.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_uri.lean	nobody provides Std.Net.IPv4Addr.ofString 
lacking	lean/tests/elab/bv_axiom_check.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_cast.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_mdata.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_shift_to_nat.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_extract.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_llvm.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_popcount.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_relation.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_structures.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_sym.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_unused.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/cancellation_context.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/context_async.lean	nobody provides Std.Internal.UV.Timer.mk 
too-slow	lean/tests/elab/versoDocCustomRenderer.lean	over 120 s 
   1137 alike
     21 differs
     22 lacking
      2 left-out
      1 too-slow
```

## The causes

Every one of the 44 files that is not alike falls under one of these. There is no `WORST` in this job; the two causes in which wean accepts what Lean refuses come first.

| files | cause | in wean |
|---|---|---|
| 1 | `maxHeartbeats` never ends anything: the count is always 0 | `wean/Runtime/World.lean`, `heartbeats` |
| 1 | the kernel ignores `LEAN_NAT_MAX_SIZE` | `wean/Kernel/Numerals.lean`, `mostBytes` |
| 17 | `IO.Process.spawn` is provided by nobody; 11 of them are `bv_decide`, which starts its solver | |
| 11 | libuv is provided by nobody: `Timer.mk` 7, `System.uptime`, `TCP.Socket.new`, `IPv4Addr.ofString`, `interfaceAddresses` 1 each | |
| 7 | what `dbg_trace` and a panic say goes past a redirected stderr | `wean/Runtime/World.lean`, `trace`; `wean/Runtime/Host.lean`, `panic` |
| 3 | `ShareCommon` shares nothing | `wean/Runtime/World.lean`, `shareQuick`, `shareIn` |
| 1 | `IO.appPath` of a program names a file that is not there | `scripts/wasm.sh`, `start` |
| 1 | no locks of files | |
| 1 | the kernel counts no unfolded declarations for `diagnostics` | |
| 1 | `Lean.openSSLVersion` is 0 | |

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

### Heartbeats (`tests/elab/versoDocCustomRenderer.lean`, too slow)

```lean
import Lean
open Lean
set_option maxHeartbeats 10 in
#eval show CoreM Unit from do
  for _ in [0:300000] do Core.checkSystem "loop"
  IO.println "never stopped"
```

- lean: `error: (deterministic) timeout at …, maximum number of heartbeats (10) has been reached`
- wean: `never stopped`

The test has two renderers that loop 100000000 times and are to be ended by their heartbeats. Lean needs 1.5 s for the file, wean had not ended after 120 s. That these loops are the whole of it is concluded from the source and the lines above; the file was not cut down itself.

### `LEAN_NAT_MAX_SIZE` (`tests/elab/nat_size_limit.lean`)

```lean
def a : Nat := 2 ^ 100
theorem t : a = 1267650600228229401496703205376 := by decide
```

with `LEAN_NAT_MAX_SIZE=8` in the environment:

- lean: ``error: (kernel) the kernel refused a `Nat` numeral because its size exceeds the maximum; …``
- wean: accepted, no message

The theorem is true, and only this variable tells the two apart. At the default limit both refuse `(2 ^ 1073741823) % 2 = 0` and `(2 ^ 1073741825) % 2 = 0` by `decide +kernel`; wean's message there lacks Lean's `; increase the LEAN_NAT_MAX_SIZE environment variable to allow it`.

### Processes (17 files)

```lean
def f : IO Unit := do IO.println (← IO.Process.output { cmd := "echo", args := #["ho"] }).stdout
#eval f
```

- lean: `ho`
- wean: `Could not find native implementation of external declaration 'IO.Process.spawn'`

```lean
import Std.Tactic.BVDecide
example (x y : BitVec 8) (h : x &&& y = x) : x ||| y = y := by bv_decide
```

- lean: no message
- wean: `nobody provides IO.Process.spawn`

### libuv (11 files)

```lean
import Std.Async
open Std.Async
#eval (Async.block (sleep 10) : IO Unit)
```

- lean: no message
- wean: `nobody provides Std.Internal.UV.Timer.mk`

Likewise, each with `Could not find native implementation of external declaration '…'` from wean:

```lean
import Std.Net
import Std.Internal.UV.System
import Std.Internal.UV.TCP
#eval (Std.Net.IPv4Addr.ofString "1.2.3.4").isSome                                               -- lean: true
#eval do let r ← Std.Net.interfaceAddresses; IO.println (decide (r.size > 0))                    -- lean: true
#eval do let t ← Std.Internal.UV.System.uptime; IO.println (decide (t > 0))                      -- lean: true
#eval do discard <| Std.Internal.UV.TCP.Socket.new                                               -- lean: no message
```

### `dbg_trace` and panics (7 files: dbgMacros, decideNative, doNotation2, doNotation5, eval, json, ptrAddr)

```lean
/-- info: 1 -/
#guard_msgs in
#eval dbg_trace "step"; 1
```

- lean: the message is `info: step`, then `info: 1`, so the docstring does not match
- wean: `step` is printed at once and the message is `info: 1` alone, so it matches

A panic, `#eval (panic! "oh" : Nat)`, does the same. Lean writes both to the stream set by `IO.setStderr`; wean's `complain` writes to the host's stderr. In files without `#guard_msgs` (dbgMacros, json) only the place or the order of the lines differs.

### Sharing (3 files: KyleAlg, sharecommon_mpz, sym_arith_reify)

```lean
import Lean
open Lean
def g (n : Nat) : Expr := mkApp (mkConst `g) (mkNatLit n)
unsafe def oneObject (e : Expr) : IO Bool :=
  return ptrAddrUnsafe e.appFn! == ptrAddrUnsafe e.appArg!
unsafe def test (n : IO.Ref Nat) : IO Unit := do
  let e := mkApp (g (← n.get)) (g (← n.get))
  IO.println s!"{← oneObject e} {← oneObject (ShareCommon.shareCommon' e)}"
#eval (do test (← IO.mkRef 7) : IO Unit)
```

- lean: `false true`
- wean: `false false`

It is more than a matter of memory: code that takes equal terms for one object finds different ones. In sym_arith_reify the atoms of a ring expression are `#[a, b, c, a, a, b, c]` instead of `#[a, b, c]`, so the same `a` becomes three variables.

### `IO.appPath` (`tests/compile/compact_closure_cross.lean`)

```lean
def main : IO Unit := do IO.println (← (← IO.appPath).pathExists)
```

- lean `--run`: `true`
- wean, `scripts/wasm.sh make` then `start`: `uncaught exception: no such file or directory … file: program_<name>.cwasm`

The test would then need `IO.Process.spawn` too.

### Locks of files (`tests/elab/handleLocking.lean`)

```lean
#eval do
  let h ← IO.FS.Handle.mk "lock.tmp" .write
  h.lock
  h.unlock
```

- lean: no message
- wean: `error: unsupported operation (error code: 95, wASI has no locks of files)`

### The kernel's diagnostics (`tests/elab/structuralNamedF.lean`)

```lean
def double (n : Nat) := match n with | 0 => 0 | n+1 => double n + 2
termination_by structural n
set_option diagnostics true in
set_option diagnostics.threshold 0 in
theorem t : double 3 = 6 := rfl
```

- lean: has a part `[kernel] unfolded declarations (max: 8, num: 13)`
- wean: the same without that part

### OpenSSL (`tests/elab/openssl.lean`)

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

- lean: `3`
- wean: `0`

## The box

4 cores, 16 GB of memory, 17 minutes for the part and 4 for the setup, `RUNNERS=3`. The comparison itself runs `nproc` files at once whatever `RUNNERS` says. Small reproducers were run on the same box while the part went on. Every step of the note worked as written; the seed's 404 for a Linux archive is the one it names.
