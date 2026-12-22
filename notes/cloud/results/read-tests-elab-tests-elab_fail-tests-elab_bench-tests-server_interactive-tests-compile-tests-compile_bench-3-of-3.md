# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3  

Commit 1fe84f5, Linux x86_64, 336 of 1249 files, 2026-12-22 19:47:03.  

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/bv_uint.lean	exit 1: 0a1,10 > bv_uint.lean:74:2-74:11: error: The prover found a counterexample, consider the following assignment: > a = 4294967295 > b = 4294967295 
    333 alike
      2 differs
      1 left-out
```
