# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit 1fe84f5, Linux x86_64, 1250 of 1250 files, 2026-12-22 20:28:28.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
too-slow	lean/tests/elab/levenshtein.lean	over 120 s 
   1243 alike
      4 differs
      2 left-out
      1 too-slow
```

## The causes

Of the 5 files that are not alike, 2 differ because of wean, 1 is only slow and 2 are the box's. This job has no `WORST`. No false declaration was seen accepted; by its limit alone wean's kernel accepts a true one that Lean gives up on (below).

`http_server_tcp`, `parser` and `watchdogRss` of `tests/compile_bench`, not alike in the run of commit 479cc7f, are alike now. The files a task made by `bind` left open are closed: that report's reproducer gives `0` in both.

| files | cause | whose |
|---|---|---|
| 1 | the kernel gives up later than Lean at the same `maxHeartbeats`: `kernel_maxheartbeats` | wean: `outsideOf` in `wean/Kernel/Environment.lean:252` |
| 1 | the word has 32 bits: `float_conversions` | wean |
| 1 | interpreted code is 6 to 8 times slower: `levenshtein` gives Lean's output after 140 s, run alone; Lean needs 29 s | wean, only slow |
| 1 | no name server is reached: `async_dns` | the box: Lean gives the same two errors |
| 1 | root may write a read-only file: `file_not_found` | the box: Lean fails alike, and without root's capabilities both pass |

The 2 left out, `dep_regions` and `bv_decide_mod`, are marked in Lean's suite as not to be run.

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

### The kernel's heartbeats (kernel_maxheartbeats)

```lean
def fib : Nat → Nat | 0 => 0 | 1 => 1 | n+2 => fib (n+1) + fib n
set_option maxHeartbeats 500 in
theorem a : fib 10000 = 100000 := by decide +kernel
```

- lean: `(kernel) deterministic timeout`
- wean: `(kernel) application type mismatch`

The theorem is false and both refuse it, with another reason. With a true one the verdict itself differs:

```lean
import Lean
open Lean Meta
def fib : Nat → Nat | 0 => 0 | 1 => 1 | n+2 => fib (n+1) + fib n
run_meta
  let value := mkNatLit 354224848179261915075
  let type ← mkEq (← mkAppM ``fib #[mkNatLit 100]) value
  let made := (← getEnv).addDeclCore 5000 0 (.thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl value }) none
  IO.println (match made with | .error .deterministicTimeout => "timeout" | .error _ => "another error" | .ok _ => "added")
```

- lean: `timeout`
- wean: `added`

### The width of `ISize` (float_conversions)

```lean
#eval (4000000000 : Float).toISize
#eval System.Platform.numBits
```

- lean: `4000000000`, `64`
- wean: `2147483647`, `32`

### Interpreted code (levenshtein)

```lean
def sum (n : Nat) : Nat := Id.run do
  let mut s := 0
  for i in [0:n] do s := s + i
  return s
#eval show IO Unit from do
  let before ← IO.monoMsNow
  let s ← IO.lazyPure fun _ => sum 2000000
  IO.println s!"{s} {(← IO.monoMsNow) - before} ms"
```

Twice each, with nothing else running:

- lean: `1999999000000 502 ms`, `453 ms`
- wean: `1999999000000 3898 ms`, `2819 ms`

## The box

4 processors, 16087 MB, `RUNNERS=4`; 39 minutes for the part, after the part `library 1/3` on the same box. Small reproducers and the 12 modules of that part were compiled at low priority while this one went on. Every step of the note worked as written.
