# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3

Commit 1cee4f6, Linux x86_64, 1249 of 1249 files, 2026-12-23 16:10:45.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
   1245 alike
      1 differs
      3 left-out
```

`WORST`: none seen, no case where wean accepts what Lean refuses. No program failed to be made, stopped or was too slow. The counts are those of 2758b99.  

## The one that differs: the box has no IPv6  

`async_udp_sockets` differs from its expected output, not from Lean: the toolchain's own `lean`, called on it as the test calls it, gives the same error at the same place here and also ends with 1.  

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

## Left out  

Lean does not compile them either: `compile/compactor_chain`, `elab_bench/cbv_arm_ldst`, `elab_bench/cbv_system_f`.  

## The box  

`nproc` 4, 16 GB, `RUNNERS` 3, 24 minutes for the part, wean made anew in it, and about 13 for the setup and the checks. Every step worked as written; the two checks after the build ran side by side, each with its own `--results`.  
