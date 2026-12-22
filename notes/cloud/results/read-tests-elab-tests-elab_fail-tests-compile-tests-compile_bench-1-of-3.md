# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit 479cc7f, Linux x86_64, 288 of 1183 files, 2026-12-22 16:05:27.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
not-made	lean/tests/compile_bench/parser.lean	 
not-made	lean/tests/compile_bench/watchdogRss.lean	 
too-slow	lean/tests/compile_bench/http_server_tcp.lean	over 120 s 
    283 alike
      1 differs
      1 left-out
      2 not-made
      1 too-slow
```
