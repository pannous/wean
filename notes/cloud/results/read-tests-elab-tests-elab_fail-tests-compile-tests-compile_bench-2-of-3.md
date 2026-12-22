# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 479cc7f, Linux x86_64, 1183 of 1183 files, 2026-12-22 16:23:11.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,36 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
not-made	lean/tests/compile/large_closure_bug.lean	 
not-made	lean/tests/compile_bench/workspaceSymbolsNewRanges.lean	 
too-slow	lean/tests/compile/incr_header_mismatch.lean	over 120 s 
too-slow	lean/tests/compile_bench/incr_header_save.lean	over 120 s 
too-slow	lean/tests/elab/grind_indexmap_trace.lean	over 120 s 
   1173 alike
      3 differs
      2 left-out
      2 not-made
      3 too-slow
```

## The causes

There is no `WORST` in this job, and no case was seen in which wean accepts what Lean refuses. Of the 8 files that are not alike, 2 have another answer because of wean, 1 because of the box, and 5 ran out of time.
The last run of this part (commit a64bc5d) had 1159 alike. Every file alike then is alike now, except the two not made.

| files | cause | in wean |
|---|---|---|
| 2 | saving a snapshot of a header (`--incr-header-save`) is slow: with `import Lean` 340 s, Lean 9 s | not located |
| 2 | a program that holds all of Lean is 110 MB of WebAssembly, and `host compile` needs about 90 s and 3 minutes of processor time; with four files at once that passes the 120 s of `make` | `host/host.c`, `compile`; the limit is `test/backend/compare.sh`'s |
| 1 | `grind_indexmap_trace` has the right answer, but after 212 s alone; Lean takes 61 s of processor time | speed only |
| 1 | the kernel counts fewer unfoldings of `Nat.rec` for `diagnostics` | not located |
| 1 | `Lean.openSSLVersion` is 0 | `wean/Runtime/Toolchain.lean`, `opensslVersion` |
| 1 | the box has no IPv6: Lean itself fails here with the same error | none |

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone unless said.

### Snapshots (incr_header_mismatch, incr_header_save)

`lean --incr-header-save=out.snap file.lean`, where the file is the one line:

| file | lean | wean |
|---|---|---|
| `import Init.Prelude` | 1.7 s | 27 s |
| `import Lean` | 8.7 s | 340 s |

Both exit 0 and write the snapshot and its `.deps`. The files are not of the same size (`import Lean`: 75990279 and 75587506 bytes; `.deps` 1290871 and 1055271); why was not looked into. The times were taken with other work on the box.
Whether the two tests pass with more time was not tried: `incr_header_mismatch` also loads a snapshot.

### Programs with all of Lean (large_closure_bug, workspaceSymbolsNewRanges)

Made by `scripts/wasm.sh make` without a limit, in 101 s and 98 s with one other process running, both print what Lean's tests expect and exit 0. Nothing but the time is wrong. No smaller file was cut.

### grind_indexmap_trace

Run alone with the test's own options and no limit: exit 0 and exactly the expected output, after 212 s. No smaller file was cut.

### The kernel's diagnostics (structuralNamedF)

```lean
def fib (n : Nat) := match n with | 0 | 1 => 1 | x+2 => fib x + fib (x+1)
termination_by structural n
set_option diagnostics true in
set_option diagnostics.threshold 0 in
theorem t : fib 3 = 3 := rfl
```

- lean: `[kernel] Nat.rec ↦ 12`
- wean: `[kernel] Nat.rec ↦ 11`

With `fib 2 = 2` both say 8, so it starts where `fib 1` is reached by two ways.

### OpenSSL (openssl)

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

- lean: `3`
- wean: `0`

### The box's network (async_tcp_server_client)

Line 83 opens a socket on `::1`. Both lean and wean: `unsupported operation (error code: 97, address family not supported)`. The line before it, the same on 127.0.0.1, gives no message in either.

## The box

4 cores, 16 GB of memory, 27 minutes for the part and about 5 for the setup, `RUNNERS=3` (`test/backend/compare.sh` does not read it: four files ran at once). Every step of the note worked as written; the seed's 404 for a Linux archive is the one it names. The box has no IPv6.
