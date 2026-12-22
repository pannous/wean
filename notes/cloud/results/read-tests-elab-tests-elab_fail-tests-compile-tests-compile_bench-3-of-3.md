# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 3 of 3

Commit a64bc5d, Linux x86_64, 1183 of 1183 files, 2026-12-22 15:08:42.

```
differs	lean/tests/elab/async_tcp_fname_errors.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.TCP.Socket.new' 
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > Could not find native implementation of external declaration 'Std.Internal.UV.UDP.Socket.new' 
differs	lean/tests/elab/bv_uint.lean	exit 1: 0a1,10 > bv_uint.lean:74:2-74:11: error: The prover found a counterexample, consider the following assignment: > a = 4294967295 > b = 4294967295 
differs	lean/tests/elab/sint_div_overflow.lean	exit 0: 5c5 < -9223372036854775808 --- > -2147483648 
lacking	lean/tests/compile_bench/http_server.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_cancellation_reasons.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_body_framing.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_expect.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_fuzz_random.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_keepalive.lean	nobody provides Std.Internal.UV.Timer.mk 
lacking	lean/tests/elab/async_http_request_headers.lean	nobody provides Std.Internal.UV.Timer.mk 
not-made	lean/tests/compile/module.lean	 
not-made	lean/tests/compile_bench/ilean_roundtrip.lean	 
not-made	lean/tests/compile_bench/server_startup.lean	 
stopped	lean/tests/elab/bv_counterexample.lean	Error: error while executing at wasm backtrace:     0: 0x266a59 - <unknown>!Runtime.gatherParts     1: 0x1c3b42 - <unknown>!Runtime.shareWaiting 
   1167 alike
      4 differs
      7 lacking
      1 left-out
      3 not-made
      1 stopped
```

`main` at a93946a, seed wean-seed-2026-12-22-6a13426f, Lean 4.34.1, wasmtime 51.0.2. The checks of section 2 gave the answers it asks for.

## By cause

All 15 files that are not alike, 6 causes. No row shows a false theorem accepted.

| | cause | files |
|---|---|---|
| 1 | `Std.Internal.UV.Timer.mk` is missing | 7: `http_server`, six `async_*` |
| 2 | three programs that hold all of Lean are translated at once, each over the 120 s for making one | 3: `module`, `ilean_roundtrip`, `server_startup` |
| 3 | `ISize` and `USize` have 32 bits | 2: `sint_div_overflow`, `bv_uint` |
| 4 | `ShareCommon.shareCommon` reads the tag of a small number as if it were an object | 1: `bv_counterexample` |
| 5 | `Std.Internal.UV.TCP.Socket.new` is missing | 1: `async_tcp_fname_errors` |
| 6 | `Std.Internal.UV.UDP.Socket.new` is missing | 1: `async_udp_sockets` |

Cause 2 is the box, not wean's answer: one after the other, by `AT_ONCE=1 test/backend/compare.sh`, all three are alike. They stay `not-made` in the counts above.

Of the 15 reproducers in the report on 6317861, 13 now answer as Lean does; the timer and the width of `ISize` still differ.

## The smallest reproducers

Each was run by both commands, as `lean <file>`. No fix was tried.

### 1, 5, 6. libuv

```lean
import Std.Internal.UV.Timer
#eval show IO Unit from do let _ ← Std.Internal.UV.Timer.mk 1 false; IO.println "made"
```

Lean: `made`. wean: `Could not find native implementation of external declaration 'Std.Internal.UV.Timer.mk'`, exit 1. The same with `Std.Internal.UV.TCP` and `TCP.Socket.new`, and with `Std.Internal.UV.UDP` and `UDP.Socket.new`.

### 2. Programs that hold all of Lean

`module.lean` alone on the box is made in 68 s, with 2 min 38 s of processor time, and prints `Hello, world!` as expected. Its module has 109 MB and the host's translation 324 MB. All three one after the other take 3 min 48 s.

### 3. The width of `USize` and `ISize`

```lean
#eval System.Platform.numBits
#eval ISize.minValue
#eval USize.size
```

Lean: `64`, `-9223372036854775808`, `18446744073709551616`. wean: `32`, `-2147483648`, `4294967296`.

```lean
import Std.Tactic.BVDecide
example (a b : USize) (h : System.Platform.numBits = 64) : a + b > a := by bv_decide
```

Both refuse with a counterexample. Lean: `a` and `b` are `18446744073709551615`. wean: `4294967295`.

### 4. `ShareCommon.shareCommon` of a small number

```lean
import Lean
#eval Lean.ShareCommon.shareCommon [0x3fffffff]
```

Lean: `[1073741823]`. wean stops: `memory fault at wasm address 0x80000006`, in `Runtime.gatherParts`. Through a tactic, where Lean accepts:

```lean
import Std.Tactic.BVDecide
example (x : BitVec 32) : x &&& 0x33333333 = 0x33333333 &&& x := by bv_decide
```

The place is `wean/Runtime/Sharing.lean:262`:

```lean
let one ← if isSmall x then pure x else if !isShareable (← tagOf x) then pure x else madeOf factory state x
```

Lean lifts the inner `←` out of both `if`, so `tagOf x` is read before `isSmall x` is asked. The address is the boxed number and 7: `2 * 0x3fffffff + 1 + 7`. A number whose address lies in the memory is read without harm, as the tag is then not used; one beyond the memory stops the program. That Lean lifts so, by the toolchain's `lean`:

```lean
def tag (n : Nat) : IO Nat := do IO.println s!"read {n}"; return n
def viaLet (small : Bool) : IO Nat := do
  let one ← if small then pure 0 else if (← tag 1) == 2 then pure 1 else pure 2
  return one
#eval viaLet true
```

It prints `read 1`, then `0`. A search of `wean/` for a second `if` with a `←` in such a line found no other.

## The box

4 cores, 16 GB of memory, 35 minutes: 7 for the setup and the checks, 21 for the part, the rest for the reproducers. Reproducers were tried on the same box while the part ran, also in the minutes in which cause 2 arose, so they took some of its time. Every step of the note worked as written; the only fault is that 120 s for making a program (`test/backend/compare.sh`) is too short for several that hold all of Lean at once.
