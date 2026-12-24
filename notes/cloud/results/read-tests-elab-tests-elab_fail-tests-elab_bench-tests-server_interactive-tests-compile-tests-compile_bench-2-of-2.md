# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 2 of 2

Commit e4f0a3f, Linux x86_64, 1874 of 1874 files, 2026-12-24 01:58:14.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
   1865 alike
      2 differs
      7 left-out
```

This job has no `WORST`; no row shows wean accepting what Lean refuses. No program failed to be made, stopped, was too slow or lacks a function. The counts and the two files that differ are those of the report at 1fa255a.  

## The two that differ: the box  

Lean's own `lean`, called here on both files with the same options, gives the same output byte for byte and the same exit 1.  

**No name server is reached** (tests/elab/async_dns):  

```lean
import Std.Internal.UV.DNS
#eval show IO Unit from do
  let p ← Std.Internal.UV.DNS.getAddrInfo "google.com" "" 0
  let .ok r ← IO.wait p.result! | throw (IO.userError "no address")
  IO.println s!"{r.size}"
```

Lean and wean: `2:0: error: no address`, exit 1.  

**No IPv6** (tests/elab/async_tcp_server_client):  

```lean
import Std.Async.TCP
open Std Async Net
#eval show IO Unit from do
  let server ← TCP.Socket.Server.mk
  server.bind (SocketAddressV6.mk (.ofParts 0 0 0 0 0 0 0 1) 9000)
```

Lean and wean: `3:0: error: unsupported operation (error code: 97, address family not supported)`, exit 1.  

What the two tests do over the net was therefore not compared.  

## Left out  

Lean's suite does not compile them either: `compile/compactor_chain`, `compile/dep_regions_miss`, `compile_bench/identifier_completion`, and `bv_decide_inequality`, `bv_decide_mod`, `cbv_arm_ldst` and `cbv_system_f` of tests/elab_bench.  

## The box  

`nproc` 4, 16087 MB, `RUNNERS=3`; 17 minutes for the part, with the second call of `scripts/wasm.sh wean` that `test/part.sh` makes. In the setup that command took 14 minutes. The seed has no archive for Linux (404), as the note says. Of the checks in section 2 those for `read` and `library` were run, at once and each with its own `--results`, both `1 alike`; the one for `lake` and `package` was not. Every other step worked as written.  
