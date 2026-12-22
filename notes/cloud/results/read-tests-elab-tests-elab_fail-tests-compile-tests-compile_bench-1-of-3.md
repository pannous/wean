# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit 6317861, Linux x86_64, 240 of 1183 files, 2026-12-22 13:49:26.

```
differs	lean/tests/compile/file_read_overflow.lean	exit 134: 0a1 > Error: the program gave the host a place outside its memory 
differs	lean/tests/compile_bench/parser.lean	exit 1: 0a1,9 > ../../src/Init/Prelude.lean:665:0: error: unexpected identifier; expected command >  > ../../src/Init/Prelude.lean:2137:0: error: unexpected identifier; expected command 
differs	lean/tests/elab/10687.lean	exit 0: 4,5d3 < tracing: foo < 5 8a7,8 
lacking	lean/tests/compile/compact_closure.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile/incr_cli_snapshot.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/http_server_tcp.lean	nobody provides Std.Internal.UV.TCP.Socket.new 
lacking	lean/tests/compile_bench/incr_header_load.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/watchdogRss.lean	nobody provides IO.Process.spawn 
    231 alike
      3 differs
      5 lacking
      1 left-out
```
