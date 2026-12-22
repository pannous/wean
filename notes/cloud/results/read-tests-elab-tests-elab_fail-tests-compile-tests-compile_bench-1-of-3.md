# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit a64bc5d, Linux x86_64, 1183 of 1183 files, 2026-12-22 15:07:05.

```
differs	lean/tests/compile_bench/incr_header_load.lean	exit 1: 0a1,5 > uncaught exception: process 'lean' exited with code 1 > stderr: > uncaught exception: no such file or directory (error code: 2) 
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.DNS.getAddrInfo' 
differs	lean/tests/elab/async_select_socket.lean	exit 1: 1,2c1 < sending client < sending client --- 
differs	lean/tests/elab/async_surface_sleep.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk' 
differs	lean/tests/elab/async_tcp_half.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
differs	lean/tests/elab/libuv.lean	exit 1: 0a1,5 > 0 > libuv.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/net_addr.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Net.IPv4Addr.toString' 
lacking	lean/tests/compile/compact_closure.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile/incr_cli_snapshot.lean	nobody provides Lean.CompactedRegion.save 
lacking	lean/tests/compile_bench/http_server_tcp.lean	nobody provides Std.Internal.UV.TCP.Socket.new 
lacking	lean/tests/elab/async_http_dispatch.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_hang_regressions.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_request_line.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_trailers.lean	nobody provides Std.Internal.UV.Timer.mk 
not-made	lean/tests/compile/expr.lean	 
not-made	lean/tests/compile/link_lake.lean	 
not-made	lean/tests/compile_bench/parser.lean	 
not-made	lean/tests/compile_bench/watchdogRss.lean	 
   1160 alike
     10 differs
      8 lacking
      1 left-out
      4 not-made
```

`main` at a93946a, seed wean-seed-2026-12-22-6a13426f, Lean 4.34.1, wasmtime 51.0.2. The checks of section 2 gave the answers it asks for.

## The causes

| cause | files |
|---|---|
| nothing of libuv: `Std.Internal.UV.*`, `Std.Net.IPv4Addr.toString`, `Lean.libUVVersion` | 12: `async_dns`, `async_select_socket`, `async_surface_sleep`, `async_tcp_half`, `libuv`, `net_addr`, `http_server_tcp`, five `async_http_*` |
| wasmtime takes over 120 s to translate a program that holds all of Lean | 4: `expr`, `link_lake`, `parser`, `watchdogRss` |
| `Lean.CompactedRegion.save` is missing | 3: `compact_closure`, `incr_cli_snapshot`, `incr_header_load` |
| the word has 32 bits | 1: `float_conversions` |
| the kernel's heartbeats are counted in larger steps than Lean's | 1: `kernel_maxheartbeats` |
| the box: root may write a read-only file, and Lean itself fails there alike | 1: `file_not_found` |

`async_dns.lean` fails in Lean too on this box, which has no name server; wean ends earlier, at the missing `getAddrInfo`.

## Verdicts

No case was seen where wean accepts a false declaration. **Accepted by wean, refused by Lean: only by a limit.** Lean counts small allocations as heartbeats, wean's kernel compares the same number with its own steps (`mostSteps`, `wean/Kernel/Environment.lean`, `wean/Kernel/Check.lean:29`), of which it takes fewer. So a true declaration passes under a limit that stops Lean:

```lean
import Lean
open Lean
def sum : Nat → Nat
  | 0 => 0
  | n+1 => (sum n + n) % 7
#eval show CoreM Unit from do
  let n := mkApp (mkConst ``sum) (mkRawNatLit 300)
  let nat := mkConst ``Nat
  let eq := mkApp3 (mkConst ``Eq [1]) nat n (mkRawNatLit (sum 300))
  let value := mkApp2 (mkConst ``Eq.refl [1]) nat (mkRawNatLit (sum 300))
  for most in [100, 1000, 3000, 10000, 30000, 100000, 1000000] do
    let made := (← getEnv).addDeclCore most.toUSize 0 (.thmDecl { name := `t, levelParams := [], type := eq, value }) none
    IO.println s!"{most} {match made with | .ok _ => "added" | .error .deterministicTimeout => "timeout" | .error _ => "other"}"
```

At 10000 Lean says `timeout` and wean `added`; below both say `timeout`, above both `added`.

In `kernel_maxheartbeats.lean` both refuse, for different reasons:

```lean
import Lean
open Lean Meta
def fib : Nat → Nat
  | 0 => 0
  | 1 => 1
  | n + 2 => fib (n + 1) + fib n
set_option maxHeartbeats 500
run_meta do
  let type ← mkEq (← mkAppM ``fib #[mkNatLit 10000]) (mkNatLit 100000)
  addDecl <| .thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl (mkNatLit 100000) }
```

Lean: `(kernel) deterministic timeout`. wean: `(kernel) declaration type mismatch, 't' has type 100000 = 100000 but it is expected to have type fib 10000 = 100000`.

## The other causes, smallest reproducers

Each is what `data/lean/wean/bin/lean` and Lean 4.34.1 say of the file.

**Nothing of libuv.** The commits 58a864f, f506e5d and 7a50f1f, which came to `main` while this part ran, are about this and are not measured here.

```lean
import Std.Internal.UV.Timer
#eval show IO Unit from do let _ ← Std.Internal.UV.Timer.mk 1 false; IO.println "made"
```
wean: `Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk'`. Lean: `made`. The same with `Std.Internal.UV.TCP` and `TCP.Socket.new`.

```lean
import Std.Net.Addr
#eval (Std.Net.IPv4Addr.ofParts 127 0 0 1).toString
```
wean: `Could not find native implementation of external declaration 'Std.Net.IPv4Addr.toString'`. Lean: `"127.0.0.1"`.

```lean
import Lean.Runtime
#eval Lean.libUVVersion >>> 16
```
wean: `0`. Lean: `1`. `Lean.openSSLVersion >>> 28` is likewise `0` in wean and `3` in Lean.

**`Lean.CompactedRegion.save` is missing**, and with it `--incr-save` and `--incr-header-save` of the command.

```lean
import Lean.CompactedRegion
#eval show IO Unit from do
  let (_, path) ← IO.FS.createTempFile
  let _ ← unsafe Lean.CompactedRegion.save path `x "kept" #[] none
  IO.println "saved"
```
wean: `Could not find native implementation of external declaration 'Lean.CompactedRegion.save'`. Lean: `saved`.

**The word has 32 bits.**

```lean
#eval (4000000000 : Float).toISize
#eval (5000000000 : Float).toUSize
```
wean: `2147483647`, `4294967295`. Lean: `4000000000`, `5000000000`.

**A program that holds all of Lean takes long to translate.** `import Lean` with an empty `main` becomes about 109 MB of WebAssembly. `scripts/wasm.sh make` took 98 s for `link_lake`, 100 s for `expr`, 90 s for `watchdogRss` and 93 s for `parser` with two at once, and 5 to 6 GB of memory each. With four at once they pass the 120 s that `test/backend/compare.sh` gives, and the row has no message. Run again by the same `compare.sh` with `AT_ONCE=2`, **all four are alike**, so none of them differs from Lean in its answer.

## Against the part before, at 6317861

1160 alike, then 1134. All reproducers of the earlier reports of parts 1 to 3 were run again. Those that still differ: libuv, `openSSLVersion`, the 32-bit word, and two that time out as Lean does but name another place (`whnf` or `transform` for `isDefEq`), as the elaborator's heartbeats are not counted one for one. Processes, `dbg_trace`, `shareCommon`, access rights, the current folder, waiting tasks, one free variable in two objects and the kernel's depth limit now give Lean's answers.

## The box

nproc 4, 16 GB of memory; 5 minutes for the setup and the checks, 21 for the part, 7 for the four programs again. What did not work as written: `RUNNERS` was 3, but the comparison of `read` does not look at it, so 4 ran at once (`AT_ONCE` is `nproc`), too many for the programs that hold all of Lean. For the first minutes the earlier reproducers ran beside the part, which slowed it further. The seed's 404 for a Linux archive was foretold.
