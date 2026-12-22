# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 2 of 3

Commit 1fe84f5, Linux x86_64, 1250 of 1250 files, 2026-12-22 20:32:14.

```
differs	lean/tests/elab/async_tcp_server_client.lean	exit 1: 0a1 > async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/structuralNamedF.lean	exit 1: 0a1,36 > [diag] Diagnostics >   [reduction] unfolded declarations (max: 79, num: 4): >     [reduction] Nat.rec ↦ 79 
too-slow	lean/tests/elab/grind_indexmap_trace.lean	over 120 s 
   1241 alike
      3 differs
      5 left-out
      1 too-slow
```

There is no `WORST` in this job, and no case was seen in which wean accepts what Lean refuses. Of the four files that are not alike, two have another answer because of wean, one is slow, and one fails here with Lean too.

Six files of this part that earlier reports name as too slow or not made are alike: `incr_header_mismatch`, `incr_header_save`, `large_closure_bug`, `workspaceSymbolsNewRanges`, `bv_decide_mul`, `cbv_aes`.

## The causes

| files | cause | in wean |
|---|---|---|
| `structuralNamedF` | the kernel counts fewer unfoldings of `Nat.rec` for `diagnostics` | not located |
| `openssl` | `Lean.openSSLVersion` is 0 | `wean/Runtime/Toolchain.lean:23`, `opensslVersion` |
| `grind_indexmap_trace` | the right answer, but after more than 120 s | speed only |
| `async_tcp_server_client` | the box has no IPv6 | none |

The five left out have a mark beside them that Lean's suite does not run them.

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`.

### The kernel's diagnostics (structuralNamedF)

```lean
def fib (n : Nat) := match n with | 0 | 1 => 1 | x+2 => fib x + fib (x+1)
termination_by structural n
set_option diagnostics true in
set_option diagnostics.threshold 0 in
theorem t : fib 3 = 3 := rfl
```

- lean: `[kernel] unfolded declarations (max: 12, num: 13)`, `[kernel] Nat.rec ↦ 12`
- wean: `[kernel] unfolded declarations (max: 11, num: 13)`, `[kernel] Nat.rec ↦ 11`

Every other line is the same; both accept the theorem. In the test itself Lean counts 80 and wean 62, again for `Nat.rec` alone.

### OpenSSL (openssl)

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

- lean: `3`
- wean: `0`

### grind_indexmap_trace

Run alone with the test's own options and no limit, both exit 0 with exactly the expected output: wean after 167 s, Lean after 36 s (44 s of processor time). Single runs. No smaller file was cut.

### The box's network (async_tcp_server_client)

Line 83 opens a socket on `::1`. Lean and wean give the same whole output: `async_tcp_server_client.lean:83:0-83:5: error: unsupported operation (error code: 97, address family not supported)`.

## The box

`nproc` 4, 16 GB of memory, 36 minutes for the part, on the box of `library` 2 of 3, whose setup and checks served both. Every step worked as written. `RUNNERS` has no effect on `read` either: four files ran at once.
