# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 2

Commit 1fa255a, Linux x86_64, 1875 of 1875 files, 2026-12-23 23:36:16.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
   1869 alike
      3 differs
      3 left-out
```

## The causes

The counts and the three files are those of the report of 0e930f8. This job has no `WORST`. Of the 3 that differ one is wean's.

| files | cause | whose |
|---|---|---|
| 1 | the version of OpenSSL is 0: `elab/openssl` | wean |
| 1 | the box has no IPv6: `elab/async_udp_sockets` | the box |
| 1 | root may write a read-only file: `elab/file_not_found` | the box |

For the last two, Lean's own binary, called here with the same options, gives the same output, byte for byte, and the same exit 1. For `elab/openssl` it gives the expected output and exit 0.

The 3 left out, `compile/dep_regions`, `elab_bench/grind_bitvec2` and `elab_bench/riscv-ast`, are not compiled by Lean's suite either.

## The smallest reproducer

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

Lean: `3`. wean: `0`. Both exit 0.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 16 minutes for the part, 15 for the setup and the checks (`2` and `1 alike`), 11 of them for `scripts/wasm.sh wean`. The seed has no archive for Linux (404), as the note says. The two checks on the command ran at once. Every step worked as written.
