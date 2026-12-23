# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 2 of 3

Commit 475a61d, Linux x86_64, 1250 of 1250 files, 2026-12-23 20:41:02.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
   1243 alike
      2 differs
      5 left-out
```

No test stopped, was too slow or lacks a function.

## Reproducers

**The version of OpenSSL is 0** (1 file: tests/elab/openssl.lean). `lean_openssl_version` in `wean/Runtime/Toolchain.lean` always answers 0.

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

Lean: `3`. wean: `0`. Both exit 0.

**No fault of wean: the box has no IPv6** (1 file: tests/elab/async_tcp_server_client.lean). Lean's own `lean` fails on the test here with the same line and the same exit 1.

```lean
import Std.Async.TCP
open Std Async Net
#eval show IO Unit from do
  let server ← TCP.Socket.Server.mk
  server.bind (SocketAddressV6.mk (.ofParts 0 0 0 0 0 0 0 1) 9000)
```

Lean and wean: `error: unsupported operation (error code: 97, address family not supported)`, exit 1.

The 5 files left out are those that Lean's suite does not compile either: tests/compile/dep_regions_miss, tests/compile_bench/identifier_completion, and bv_decide_inequality, grind_bitvec2 and riscv-ast of tests/elab_bench.

## The box

`nproc` 4, 16 GB of memory, 16 minutes with 3 runners. In the setup `scripts/wasm.sh wean` took 10 minutes. Every step of `notes/cloud/compare.md` worked as written; the two comparisons of section 2 were run in one call, `2 alike`.
