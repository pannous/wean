# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 479cc7f, Linux x86_64, 720 of 1183 files, 2026-12-22 16:15:11.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
not-made	lean/tests/compile/large_closure_bug.lean	 
not-made	lean/tests/compile_bench/workspaceSymbolsNewRanges.lean	 
too-slow	lean/tests/compile/incr_header_mismatch.lean	over 120 s 
too-slow	lean/tests/compile_bench/incr_header_save.lean	over 120 s 
too-slow	lean/tests/elab/grind_indexmap_trace.lean	over 120 s 
    712 alike
      1 differs
      2 left-out
      2 not-made
      3 too-slow
```
