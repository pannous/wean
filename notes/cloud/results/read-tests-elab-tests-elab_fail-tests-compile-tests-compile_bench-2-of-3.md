# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit a64bc5d, Linux x86_64, 1183 of 1183 files, 2026-12-22 15:00:04.

```
differs	lean/tests/compile/compact_closure_cross.lean	exit 1: 1,2c1,4 < cross 7 < cross 99 --- 
differs	lean/tests/elab/2552.lean	exit 1: 0a1,10 > 2552.lean:23:78-23:87: error: (deterministic) timeout at `whnf`, maximum number of heartbeats (5000) has been reached >  > Note: Use `set_option maxHeartbeats <num>` to set the limit.
differs	lean/tests/elab/9971.lean	exit 1: 0a1,6 > 9971.lean:17:9-17:20: error: (deterministic) timeout at `transform`, maximum number of heartbeats (2000) has been reached >  > Note: Use `set_option maxHeartbeats <num>` to set the lim
differs	lean/tests/elab/async_select_timer.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_systems_info.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.System.uptime' 
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/grind_indexmap_trace.lean	exit 1: 0a1,33 > grind_indexmap_trace.lean:272:11-272:18: error: (deterministic) timeout at `whnf`, maximum number of heartbeats (200000) has been reached >  > Note: Use `set_option maxHeartbeats <num
differs	lean/tests/elab/networkInterfaces.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Net.interfaceAddresses' 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/structWithAlgTCSynth.lean	exit 1: 54a55,63 > structWithAlgTCSynth.lean:1292:4-1292:32: error: failed to synthesize >   Semiring (Quot_r R M ⧸ I) > (deterministic) timeout at `typeclass`, maximum number of heartbeats (500) ha
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,36 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
lacking	lean/tests/compile/incr_header_mismatch.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile_bench/incr_header_save.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/elab/async_cancellation.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_body.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz_limits.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_response_framing.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_uri.lean	nobody provides Std.Net.IPv4Addr.ofString 
lacking	lean/tests/elab/cancellation_context.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/context_async.lean	nobody provides Std.Internal.UV.Timer.mk 
stopped	lean/tests/elab/bv_popcount.lean	Error: error while executing at wasm backtrace:     0: 0x266a59 - <unknown>!Runtime.gatherParts     1: 0x1c3b42 - <unknown>!Runtime.shareWaiting 
stopped	lean/tests/elab/bv_sym.lean	Error: error while executing at wasm backtrace:     0: 0x266a59 - <unknown>!Runtime.gatherParts     1: 0x1c3b42 - <unknown>!Runtime.shareWaiting 
   1159 alike
     11 differs
      9 lacking
      2 left-out
      2 stopped
```

## The causes

Every one of the 22 files that is not alike falls under one of these. There is no `WORST` in this job, and no case was seen in which wean accepts what Lean refuses.
The last run of this part (commit 6317861) had 1137 alike; 4 of today's files were alike then: 2552, 9971, grind_indexmap_trace and structWithAlgTCSynth.

| files | cause | in wean |
|---|---|---|
| 11 | libuv is provided by nobody: `Timer.mk` 7, `System.uptime`, `TCP.Socket.new`, `IPv4Addr.ofString`, `interfaceAddresses` 1 each. `main` has had parts of it since 58a864f, which this run does not hold | |
| 4 | heartbeats are counted too fast, so wean gives up where Lean succeeds | the interpreter, `wean/Runtime/Memory.lean`, `allocate` |
| 2 | sharing a value with a large `Nat` in it stops the program: memory fault | `wean/Runtime/Sharing.lean`, `gatherParts` |
| 2 | `Lean.CompactedRegion.save` is provided by nobody | |
| 1 | a program cannot start itself: `IO.appPath` names the `.cwasm`, which the system does not execute | `scripts/wasm.sh`, `start` |
| 1 | the kernel counts fewer unfoldings of `Nat.rec` for `diagnostics` | |
| 1 | `Lean.openSSLVersion` is 0 | `wean/Runtime/Toolchain.lean`, `opensslVersion` |

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

### A large `Nat` in a shared value (bv_popcount, bv_sym)

```lean
import Lean.Util.ShareCommon
def share (n : IO.Ref Nat) : IO Unit := do
  IO.println (repr (Lean.ShareCommon.shareCommon (some (← n.get))))
#eval (do share (← IO.mkRef 0x33333333) : IO Unit)
```

- lean: `some 858993459`
- wean: `memory fault at wasm address 0x6666666e … out of bounds memory access`, in `Runtime.gatherParts`, exit 134

With `5` for the number both answer alike. By `bv_decide`, where the tests meet it:

```lean
import Std.Tactic.BVDecide
example (x : BitVec 32) : x &&& 0x33333333 = 0x33333333 &&& x := by bv_decide
```

The address is 7 past `0x66666667`, which is the small number `0x33333333` as a value: its tag is read as if it were an object. In `gatherParts` the line `if isSmall x then pure x else if !isShareable (← tagOf x) …` looks as if it guarded this, but the `←` in the second condition is probably lifted before the whole `if` (concluded from the address and the source, not tested by a change). A number whose value as an address lies inside the memory reads some other byte and goes unnoticed: `0x10000000` in the `bv_decide` example gives no fault, nor does `0x33333333` in the first after `import Lean`, whose memory is larger.

### Heartbeats (2552, 9971, grind_indexmap_trace, structWithAlgTCSynth)

```lean
set_option maxHeartbeats 200 in
example : (List.range 60).foldl (· + ·) 0 = 1770 := by decide
```

- lean: no message; it passes from a limit between 50 and 100
- wean: `error: (deterministic) timeout …, maximum number of heartbeats (200) has been reached`; it passes from a limit between 200 and 300

What is counted, in interpreted code:

```lean
@[noinline] def count (n : Nat) : IO Unit := do
  let a ← IO.getNumHeartbeats
  let mut s := 0
  for i in [0:n] do s := s + i
  let b ← IO.getNumHeartbeats
  IO.println s!"{b - a} {s}"
#eval count 1000
```

- lean: `35 499500`
- wean: `3023 499500`, 3 a round

Compiled, as `def main := count 1000`, both say `2 499500`: here it is the interpreter's own objects that are counted. Whether these are also the whole difference in the tests was not measured. Evaluating, unifying and checking `List.range 50` in `MetaM` costs 12798 in lean and 22374 in wean.
2552, 9971 and structWithAlgTCSynth answer as Lean does once their limits are raised, and so does grind_indexmap_trace at 600000, though it takes wean 2 minutes: with its limit right it may be over the 120 s of a test.

### libuv (11 files)

```lean
import Std.Async
open Std.Async
#eval (Async.block (sleep 10) : IO Unit)
```

- lean: no message
- wean: `nobody provides Std.Internal.UV.Timer.mk`

Likewise, each in a file of its own, with `Could not find native implementation of external declaration '…'` from wean:

```lean
import Std.Net
import Std.Internal.UV.System
import Std.Internal.UV.TCP
#eval (Std.Net.IPv4Addr.ofString "1.2.3.4").isSome                                               -- lean: true
#eval do let r ← Std.Net.interfaceAddresses; IO.println (decide (r.size > 0))                    -- lean: true
#eval do let t ← Std.Internal.UV.System.uptime; IO.println (decide (t > 0))                      -- lean: true
#eval do discard <| Std.Internal.UV.TCP.Socket.new                                               -- lean: no message
```

### Compacted regions (incr_header_mismatch, incr_header_save)

```lean
import Lean.CompactedRegion
open Lean
#eval discard <| CompactedRegion.save "r.tmp" `test (1, 2) #[] none
```

- lean: no message
- wean: `Could not find native implementation of external declaration 'Lean.CompactedRegion.save'`

### A program that starts itself (compact_closure_cross)

```lean
def main (args : List String) : IO Unit := do
  if args.isEmpty then
    let self ← IO.appPath
    IO.print (← IO.Process.run { cmd := self.toString, args := #["again"] })
  else IO.println "again"
```

- lean, compiled by `leanc`: `again`
- wean, `scripts/wasm.sh run`: `could not execute external process '…/program_exec.cwasm'`, exit 255 of the child

The test then needs `CompactedRegion.save` too.

### The kernel's diagnostics (structuralNamedF)

```lean
def fib (n : Nat) := match n with | 0 | 1 => 1 | x+2 => fib x + fib (x+1)
termination_by structural n
set_option diagnostics true in
set_option diagnostics.threshold 0 in
theorem t : fib 3 = 3 := rfl
```

- lean: `[kernel] Nat.rec ↦ 12`
- wean: `[kernel] Nat.rec ↦ 11`

For `fib 20 = 10946` it is 80 and 62; the kernel's other five counts there are the same.

### OpenSSL (openssl)

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

- lean: `3`
- wean: `0`

## The box

4 cores, 16 GB of memory, 14 minutes for the part and about 5 for the setup, `RUNNERS=3`. Small reproducers were run on the same box while the part went on. Every step of the note worked as written; the seed's 404 for a Linux archive is the one it names.
