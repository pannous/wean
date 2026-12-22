# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 2 of 3

Commit 5eee666, Linux x86_64, 1056 of 1250 files, 2026-12-22 22:56:47.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,36 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
   1051 alike
      3 differs
      2 left-out
```
