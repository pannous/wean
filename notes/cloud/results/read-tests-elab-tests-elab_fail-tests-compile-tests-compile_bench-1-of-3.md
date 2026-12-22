# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit 6317861, Linux x86_64, 624 of 1183 files, 2026-12-22 13:57:10.

```
differs	lean/tests/compile/file_read_overflow.lean	exit 134: 0a1 > Error: the program gave the host a place outside its memory 
differs	lean/tests/compile_bench/parser.lean	exit 1: 0a1,9 > ../../src/Init/Prelude.lean:665:0: error: unexpected identifier; expected command >  > ../../src/Init/Prelude.lean:2137:0: error: unexpected identifier; expected command 
differs	lean/tests/elab/10687.lean	exit 0: 4,5d3 < tracing: foo < 5 8a7,8 
differs	lean/tests/elab/async_base_functions.lean	exit 1: 0a1,5 > PANIC at racer elab.async_base_functions:36:2: assertion violation: ( __do_lift._@.elab.async_base_functions.737594841._hygCtx._hyg.47.0 ) == 10 >  >  
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.DNS.getAddrInfo' 
differs	lean/tests/elab/async_select_socket.lean	exit 1: 1,2c1 < sending client < sending client --- 
differs	lean/tests/elab/async_surface_sleep.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_tcp_half.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/currentDir.lean	exit 1: 0a1,3 > /home/user/wean/lean/tests/elab > /home/user/wean/lean/tests/elab/.. > currentDir.lean:18:0-18:5: error: expected /home/user/wean/lean/tests, got /home/user/wean/lean/tests/elab/.. 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,10 > file_not_found.lean:48:0-48:5: error: unsupported operation (error code: 95, wASI has no rights of files) > file_not_found.lean:47:0-47:11: error: ❌️ Docstring on `#guard_msgs` do
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/grind_clean_den.lean	exit 1: 0a1,9 > grind_clean_den.lean:24:73-24:78: error: kernel type checker failed at >   IsCharP α 0 > with error message 
differs	lean/tests/elab/grind_pp_attr.lean	exit 1: 0a1,72 > @[grind =] > example := >   0 
lacking	lean/tests/compile/compact_closure.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile/incr_cli_snapshot.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/http_server_tcp.lean	nobody provides Std.Internal.UV.TCP.Socket.new 
lacking	lean/tests/compile_bench/incr_header_load.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/watchdogRss.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/async_http_dispatch.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_hang_regressions.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_request_line.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_trailers.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/bv_arith.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_bitwise.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_rewriter.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_shift_symbolic.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_types.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_errors.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_inequality.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_parametric_struct.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_reflection_stress.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_sint.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_substructure.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_uninterpreted.lean	nobody provides IO.Process.spawn 
    588 alike
     13 differs
     22 lacking
      1 left-out
```
