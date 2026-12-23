# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 2 of 2

Commit 0e930f8, Linux x86_64, 1874 of 1874 files, 2026-12-23 22:41:31.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
   1865 alike
      2 differs
      7 left-out
```

`WORST`: none seen, no case where wean accepts what Lean refuses. No program failed to be made, stopped, was too slow or lacks a function.  

## Compiled programs on the shared library (0e930f8e7)  

No compiled program ends otherwise than before. Of the 50 programs of this part (35 of tests/compile, 15 of tests/compile_bench) 47 are alike and 3 left out; the three reports at 475a61d name no compiled program that differs either.  

By the imports in their `.wasm`, 7 of the 47 run on wean's own code: `compile/expr`, `compile/large_closure_bug`, `compile/link_lake`, `compile/module`, `compile_bench/parser`, `compile_bench/server_startup`, `compile_bench/watchdogRss`. Made and run a second time, all 7 were alike again. The other 40 are whole in themselves, so they say nothing of the shared library. The programs of part 1 of 2 were not looked at here.  

`compile/rbmap_library` and `compile_bench/rbmap_library` are different tests, but `scripts/wasm.sh make` names the program of both `program_rbmap_library`, so two runners at once may overwrite each other's. Each made and run alone is alike.  

## The two that differ: the box  

Lean's own `lean`, called on both files with the same options, gives the same output byte for byte and the same exit 1.  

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

`nproc` 4, 16 GB, `RUNNERS` 3; 23 minutes for the part, with the second `scripts/wasm.sh wean` that `test/part.sh` makes. In the setup that command and the two checks of section 2 took 14 minutes. The seed has no archive for Linux (404), as the note says. For the second check `compile/uset` was run in the place of `lean/src/Init/Core.lean`, which is for `library`. Every other step worked as written.  
