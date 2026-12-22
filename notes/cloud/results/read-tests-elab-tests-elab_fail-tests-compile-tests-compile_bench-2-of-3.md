# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 479cc7f, Linux x86_64, 1183 of 1183 files, 2026-12-22 16:23:11.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,36 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
not-made	lean/tests/compile/large_closure_bug.lean	 
not-made	lean/tests/compile_bench/workspaceSymbolsNewRanges.lean	 
too-slow	lean/tests/compile/incr_header_mismatch.lean	over 120 s 
too-slow	lean/tests/compile_bench/incr_header_save.lean	over 120 s 
too-slow	lean/tests/elab/grind_indexmap_trace.lean	over 120 s 
   1173 alike
      3 differs
      2 left-out
      2 not-made
      3 too-slow
```
