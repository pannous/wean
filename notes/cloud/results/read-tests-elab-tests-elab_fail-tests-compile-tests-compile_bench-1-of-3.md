# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3  

Commit 479cc7f, Linux x86_64, 1183 of 1183 files, 2026-12-22 16:21:23.  

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
not-made	lean/tests/compile_bench/parser.lean	 
not-made	lean/tests/compile_bench/watchdogRss.lean	 
too-slow	lean/tests/compile_bench/http_server_tcp.lean	over 120 s 
too-slow	lean/tests/elab/levenshtein.lean	over 120 s 
   1174 alike
      4 differs
      1 left-out
      2 not-made
      2 too-slow
```
