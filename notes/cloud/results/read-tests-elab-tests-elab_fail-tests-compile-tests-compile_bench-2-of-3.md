# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 6317861, Linux x86_64, 960 of 1183 files, 2026-12-22 13:58:19.

```
differs	lean/tests/compile/compact_closure_cross.lean	exit 1: 1,2c1,2 < cross 7 < cross 99 --- 
differs	lean/tests/elab/KyleAlg.lean	exit 0: 1,7c1,7 < 31 < 38 < 45 
differs	lean/tests/elab/Process.lean	exit 1: 1,12c1 < 1 < 0 < "ho!\n" 
differs	lean/tests/elab/async_select_timer.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_systems_info.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.System.uptime' 
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/dbgMacros.lean	exit 0: 1a2,4 > PANIC at g elab.dbgMacros:10:14: unreachable code has been reached > PANIC at h elab.dbgMacros:16:0: assertion violation: x != 0 > f2, x: 10 
differs	lean/tests/elab/decideNative.lean	exit 1: 0a1,6 > step > output:  > decideNative.lean:39:0-39:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: 
differs	lean/tests/elab/doNotation2.lean	exit 1: 0a1,32 > >>> xs: [1, 2, 3] > >>> xs: [10] > >> x: 1 
differs	lean/tests/elab/doNotation5.lean	exit 1: 0a1,14 > nat exception 1010 > string exception balance is zero > (Except.ok (Except.ok 1010), 1000) 
differs	lean/tests/elab/docstringRewrites.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'IO.Process.spawn' 
differs	lean/tests/elab/eval.lean	exit 1: 0a1,40 > (_ + 1, _ + 1) > (_ + 1, _ + 1) > (_, 0) 
differs	lean/tests/elab/handleLocking.lean	exit 1: 0a1,15 > handleLocking.lean:21:0-21:5: error: unsupported operation (error code: 95, wASI has no locks of files) > handleLocking.lean:20:0-20:11: error: ❌️ Docstring on `#guard_msgs` does 
differs	lean/tests/elab/json.lean	exit 0: 0a1,9 > 0.000000 > 0.000000 > 1.000000 
differs	lean/tests/elab/nat_size_limit.lean	exit 1: 0a1,19 > 340282366920938463463374607431768211456 > nat_size_limit.lean:28:0-28:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/networkInterfaces.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Net.interfaceAddresses' 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/ptrAddr.lean	exit 1: 0a1,9 > >> 309045912 > >> (1, 2) == (1, 2) > 0 
differs	lean/tests/elab/sharecommon_mpz.lean	exit 1: 0a1,9 > 1000000000000000000000000001 > 1000000000000000000000000001 > false 
lacking	lean/tests/compile/incr_header_mismatch.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/compile_bench/incr_header_save.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/5664.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/6043.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/async_cancellation.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_body.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz_limits.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_response_framing.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_uri.lean	nobody provides Std.Net.IPv4Addr.ofString 
lacking	lean/tests/elab/bv_axiom_check.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_cast.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_mdata.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_decide_shift_to_nat.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_extract.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_llvm.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_popcount.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_relation.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_structures.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_sym.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/bv_unused.lean	nobody provides IO.Process.spawn 
lacking	lean/tests/elab/cancellation_context.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/context_async.lean	nobody provides Std.Internal.UV.Timer.mk 
    917 alike
     19 differs
     22 lacking
      2 left-out
```
