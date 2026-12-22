# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 3 of 3  

Commit 1fe84f5, Linux x86_64, 1249 of 1249 files, 2026-12-22 20:00:41.  

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/bv_uint.lean	exit 1: 0a1,10 > bv_uint.lean:74:2-74:11: error: The prover found a counterexample, consider the following assignment: > a = 4294967295 > b = 4294967295 
differs	lean/tests/elab/sint_div_overflow.lean	exit 0: 5c5 < -9223372036854775808 --- > -2147483648 
   1243 alike
      3 differs
      3 left-out
```

No program failed to be made, stopped or was too slow. Left out, as Lean does not compile them either: `compile/compactor_chain`, `elab_bench/cbv_arm_ldst`, `elab_bench/cbv_system_f`.  

## By cause  

| | cause | files |  
|---|---|---|  
| 1 | `System.Platform.numBits` is 32 in compiled code, so `USize` and `ISize` are | 2: `bv_uint`, `sint_div_overflow` |  
| 2 | the box has no IPv6 | 1: `async_udp_sockets` |  

**wean accepts what Lean refuses, by cause 1**: `numBits = 32`, by compiled code. The theorem rests on an axiom of `native_decide` or on `Lean.trustCompiler`, and is listed so. Known from the last run (479cc7f), and still so.  

## The smallest reproducers  

Each was run by both commands, as `lean <file>`.  

### 1. The width of the machine  

Accepted by wean, refused by Lean:  

```lean
theorem narrow : System.Platform.numBits = 32 := by native_decide
#print axioms narrow
```

- Lean: ``Tactic `native_decide` evaluated that the proposition System.Platform.numBits = 32 is false``, exit 1  
- wean: `'narrow' depends on axioms: [narrow._native.native_decide.ax_1_1]`, exit 0  

With `= 64` it is the other way round: Lean accepts, wean refuses. The same without a tactic:  

```lean
set_option linter.deprecated false
def narrow : Bool := System.Platform.numBits == 32
theorem t : Lean.reduceBool narrow = true := rfl
#print axioms t
```

- Lean: `Not a definitional equality`, exit 1  
- wean: `'t' depends on axioms: [Lean.trustCompiler]`, exit 0  

Without compiled code both refuse with the same words: `theorem t : System.Platform.numBits = 32 := by decide`.  

`bv_uint`:  

```lean
import Std.Tactic.BVDecide
example (a b : USize) (h : System.Platform.numBits = 64) : a + b > a := by bv_decide
```

Both refuse with a counterexample, `a` and `b` alike. Lean: `18446744073709551615`. wean: `4294967295`, though the hypothesis says 64.  

`sint_div_overflow`:  

```lean
#eval System.Platform.numBits
#eval ISize.minValue
```

- Lean: `64`, `-9223372036854775808`  
- wean: `32`, `-2147483648`  

### 2. IPv6  

No difference from Lean: the toolchain's own `lean` gives the same error at the same place on this box, `42:0: error: unsupported operation (error code: 97, address family not supported)`. What the test does over IPv6 was not compared.  

## The box  

`nproc` 4, 16 GB, 21 minutes for the part, on the box of `library` 3 of 3, whose setup and checks served both. Every step worked as written.  
