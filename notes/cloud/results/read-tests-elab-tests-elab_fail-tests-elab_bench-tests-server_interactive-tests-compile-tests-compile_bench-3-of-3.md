# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3

Commit 038737e, Linux x86_64, 1249 of 1249 files, 2026-12-23 10:19:57.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
   1245 alike
      1 differs
      3 left-out
```

`WORST`: none seen, no case where wean accepts what Lean refuses. No program failed to be made, stopped or was too slow.  

## The one that differs: the box has no IPv6  

`async_udp_sockets` differs from its expected output, not from Lean: the toolchain's own `lean` gives the same error at the same place here and also ends with 1.  

```lean
import Std.Internal.UV.UDP
import Std.Net.Addr
open Std.Net
def bind6 : IO Unit := do
  let s ← Std.Internal.UV.UDP.Socket.new
  s.bind (SocketAddress.v6 { addr := .ofParts 0 0 0 0 0 0 0 1, port := 0 })
#eval bind6
```

- Lean: `7:0: error: unsupported operation (error code: 97, address family not supported)`, exit 1  
- wean: the same, exit 1  

What the test does over IPv6 was not compared.  

## The reproducers of the run at 86de280, tried again  

The five files that wean refused there (`3554`, `acLt_timeout`, `grind_lint_std_hashmap`, `kernel_is_prop_issue`, `uintCtors`) are alike.  

| reproducer | Lean | wean |  
|---|---|---|  
| a theorem added after `IO.addHeartbeats 1000000000`, limit 200000000 | `accepted` | the same |  
| the same directly and in a task, after 5000000 heartbeats, limit 1800000 | `direct true, in a task true, a task begins over 5000000: false` | the same |  
| `#print axioms bar` after a proof of `bar` that ran out of heartbeats | `[sorryAx]` | the same |  
| `(3 : UInt16).toBitVec`, `(3 : UInt16).toFin`, `(3 : Int16).toBitVec` | `0x0003#16`, `3`, `0x0003#16` | the same |  

In the third the elaborator's own timeout is at the same place, but Lean names `isDefEq` and wean `whnf`: with a limit of 100 the two reach it at different steps.  

## Left out  

Lean does not compile them either: `compile/compactor_chain`, `elab_bench/cbv_arm_ldst`, `elab_bench/cbv_system_f`.  

## The box  

`nproc` 4, 16 GB, `RUNNERS` 3, 29 minutes for the part, wean made anew in it, and 16 for the setup and the checks, all as expected. Every step worked as written.  
