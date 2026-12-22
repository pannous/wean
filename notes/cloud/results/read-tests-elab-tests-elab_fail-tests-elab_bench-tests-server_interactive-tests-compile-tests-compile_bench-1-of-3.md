# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit 5eee666, Linux x86_64, 1250 of 1250 files, 2026-12-22 22:57:18.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
not-made	lean/tests/compile/expr.lean	exit 137 of 600 s at most: /home/user/wean/scripts/wasm.sh: line 127: 29626 Killed                  "$host" compile "$2.wasm" "$2.cwasm" 
stopped	lean/tests/compile/file_read_overflow.lean	Error: error while executing at wasm backtrace:     0:   0x46de - <unknown>!Runtime.sizeOfWide     1:   0x17ba - <unknown>!Runtime.readBytes 
   1243 alike
      3 differs
      2 left-out
      1 not-made
      1 stopped
```

## The causes

Of the 5 files that are not alike, 2 differ because of wean, 1 is only short of memory and 2 are the box's. This job has no `WORST`. No false declaration was seen accepted; by its limit alone wean's kernel accepts a true one that Lean gives up on (below).

`float_conversions` and `levenshtein`, not alike in the run of commit 1fe84f5, are alike now. `file_read_overflow` was alike there and is new.

| files | cause | whose |
|---|---|---|
| 1 | a count of bytes from `2 ^ 32` on stops the program instead of an error: `file_read_overflow` | wean, new: `sizeOfWide` in `wean/Runtime/Array.lean:46` |
| 1 | the kernel gives up later than Lean at the same `maxHeartbeats`: `kernel_maxheartbeats` | wean |
| 1 | the system stopped the host's compiler for want of memory (4.6 GB in one process, four tests at once): `expr` is alike when run again beside one other test | the box |
| 1 | no name server is reached: `async_dns` | the box: Lean gives the same two errors |
| 1 | root may write a read-only file: `file_not_found` | the box: Lean fails alike |

The 2 left out, `dep_regions` and `bv_decide_mod`, are marked in Lean's suite as not to be run.

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

### A count of bytes that no address holds (file_read_overflow)

```lean
#eval show IO Unit from do
  let (h, _) ← IO.FS.createTempFile
  try discard <| h.read (0 - 1) catch e => IO.println e
```

- lean: `resource exhausted (error code: 12, not enough memory)`
- wean: exit 134, a trap in `Runtime.sizeOfWide`, called by `Runtime.readBytes`; `catch` does not see it

`IO.getRandomBytes (0 - 1)` has the same two answers; no test of this part holds it. `readBytes` and `randomBytes` are the two callers of `sizeOfWide` in `wean/Runtime/World.lean`. With the count `4294967295` wean gives the error as it should.

A count that Lean's machine can hold differs too: with `(← h.read 4294967296).size` on the empty file lean prints `0` and wean stops; with `4294967295` lean prints `0` and wean gives the error of memory.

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

### Interpreted code, alike but slower

`levenshtein`, with nothing else running: lean 18 s, wean 60 s, of the 120 s allowed.

## The box

4 processors, 16087 MB, `RUNNERS=4`; 25 minutes for the part, after the part `library 1/3` on the same box. For this job `test/backend/compare.sh` does not read `RUNNERS`: it runs as many tests at once as `AT_ONCE` says, else `nproc`. Making a program that holds all of Lean took up to 4.6 GB, so four at once can be too many for 16 GB. Every other step of the note worked as written.
