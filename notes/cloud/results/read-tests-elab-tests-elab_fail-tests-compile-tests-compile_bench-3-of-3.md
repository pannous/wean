# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 3 of 3  

Commit 479cc7f, Linux x86_64, 1183 of 1183 files, 2026-12-22 16:19:38.  

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/bv_uint.lean	exit 1: 0a1,10 > bv_uint.lean:74:2-74:11: error: The prover found a counterexample, consider the following assignment: > a = 4294967295 > b = 4294967295 
differs	lean/tests/elab/sint_div_overflow.lean	exit 0: 5c5 < -9223372036854775808 --- > -2147483648 
not-made	lean/tests/compile/module.lean	 
not-made	lean/tests/compile_bench/ilean_roundtrip.lean	 
not-made	lean/tests/compile_bench/server_startup.lean	 
   1176 alike
      3 differs
      1 left-out
      3 not-made
```

`main` at e28ffd9, seed wean-seed-2026-12-22-6a13426f, Lean 4.34.1, wasmtime 51.0.2. The checks of section 2 gave the answers it asks for.  

## By cause  

Of the 6 files that are not alike, 2 are wean's, by one cause; 4 are the box's.  

| | cause | files |  
|---|---|---|  
| 1 | `System.Platform.numBits` is 32, so `USize` and `ISize` are | 2: `bv_uint`, `sint_div_overflow` |  
| 2 | a program that holds all of Lean takes longer to make than the 120 s of `compare.sh`, when four are made at once | 3: `module`, `ilean_roundtrip`, `server_startup` |  
| 3 | the box has no IPv6 | 1: `async_udp_sockets` |  

**wean accepts what Lean refuses, by cause 1**: `numBits = 32`, by compiled code. The theorem rests on an axiom of `native_decide` or on `Lean.trustCompiler`, and is listed so.  

## The smallest reproducers  

Each was run by both commands, as `lean <file>`.  

### 1. The width of the machine  

Accepted by wean, refused by Lean:  

```lean
theorem narrow : System.Platform.numBits = 32 := by native_decide
#print axioms narrow
```

Lean: ``Tactic `native_decide` evaluated that the proposition System.Platform.numBits = 32 is false``, exit 1. wean: `'narrow' depends on axioms: [narrow._native.native_decide.ax_1_1]`, exit 0. With `= 64` it is the other way round: Lean accepts and wean refuses.  

The same without a tactic:  

```lean
set_option linter.deprecated false
def narrow : Bool := System.Platform.numBits == 32
theorem t : Lean.reduceBool narrow = true := rfl
#print axioms t
```

Lean: `Not a definitional equality`, exit 1. wean: `'t' depends on axioms: [Lean.trustCompiler]`, exit 0.  

Without compiled code both refuse alike: `theorem t : System.Platform.numBits = 32 := by decide`.  

`bv_uint`:  

```lean
import Std.Tactic.BVDecide
example (a b : USize) (h : System.Platform.numBits = 64) : a + b > a := by bv_decide
```

Both refuse with a counterexample. Lean: `a = 18446744073709551615`, `b = 18446744073709551615`. wean: `a = 4294967295`, `b = 4294967295`, though the hypothesis says 64.  

`sint_div_overflow`:  

```lean
#eval System.Platform.numBits
#eval ISize.minValue
```

Lean: `64`, `-9223372036854775808`. wean: `32`, `-2147483648`.  

### 2. The time to make a program  

No difference from Lean. `bash test/backend/compare.sh <file>`, unchanged, says `alike` for each of the three when it runs alone: `module` in 72 s, `ilean_roundtrip` in 69 s, `server_startup` in 81 s, the program's run included. While the part ran, `wasm.sh make` of the first two took 177 s and 175 s. The limit is the `timeout 120` in `one` of `test/backend/compare.sh`; `SECONDS_EACH` does not change it.  

### 3. IPv6  

No difference from Lean. Lean itself gives the same error at the same place on this box, `42:0: unsupported operation (error code: 97, address family not supported)`. The IPv4 half of the test passes, but the IPv6 half was not compared.  

## Against the report of 6317861  

The reproducers of that report were run again: of its 16 causes only the 32 bits remain. The two programs for causes 13 and 14, TCP and UDP sockets, were not written out there and not run again; `async_tcp_fname_errors` is alike now.  

## The box  

4 cores, 16 GB of memory, 35 minutes: 5 for the setup and the checks, 23 for the part, 4 for the three programs alone. Every step of the note worked as written. During the first five minutes of the part, while programs were made, the old reproducers and two more `make` ran beside it, which may have pushed the three over their limit.  
