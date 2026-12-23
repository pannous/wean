# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 2

Commit 0e930f8, Linux x86_64, 1875 of 1875 files, 2026-12-23 22:38:24.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
   1869 alike
      3 differs
      3 left-out
```

## The compiled programs on wean's own lean (0e930f8e7)

**None ends otherwise than before.** This part has 51 files of tests/compile and tests/compile_bench: 50 are alike, 1 is left out (`compile/dep_regions`, which Lean's suite does not compile either). The three reports of 475a61d, which together cover both folders, name no compiled program that is not alike.

**Only 2 of the 50 are made on the library**, by the imports in their `.wasm`: `compile_bench/ilean_roundtrip` (17 KB) and `compile_bench/workspaceSymbolsNewRanges` (748 KB). The other 48 are whole in themselves, as they do not reach `Lean.Environment`; 6 of them import a small module of Lean (`Lean.Data.PersistentHashMap`, `Lean.Data.Trie`, `Lean.CompactedRegion`). So this part says little of the new linking: two programs.

The other half of the two folders is in part 2 and was not looked at here. Not tried: `test/backend/foreign.sh`, plugins and `supportInterpreter`, which this job does not reach.

## The causes

This job has no `WORST`. Of the 3 that differ one is wean's.

| files | cause | whose |
|---|---|---|
| 1 | the version of OpenSSL is 0: `elab/openssl` | wean, known from the report of 475a61d |
| 1 | the box has no IPv6: `elab/async_udp_sockets` | the box |
| 1 | root may write a read-only file: `elab/file_not_found` | the box |

For the last two, Lean's own binary, called here with the same options, gives the same output, byte for byte, and the same exit 1.

The other 2 left out, `elab_bench/grind_bitvec2` and `elab_bench/riscv-ast`, are not compiled by Lean's suite either.

## The smallest reproducer

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

Lean: `3`. wean: `0`. Both exit 0.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 21 minutes for the part, 16 for the setup and the checks (`1 alike`). The seed has no archive for Linux (404), as the note says. Every step worked as written.
