# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 2

Commit e4f0a3f, Linux x86_64, 1875 of 1875 files, 2026-12-24 01:56:02.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/openssl.lean	exit 1: 0a1,5 > 0 > openssl.lean:5:0-5:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
   1869 alike
      3 differs
      3 left-out
```

## The causes

This job has no `WORST`: it compares outputs, and no file showed wean accepting what Lean refuses. No program failed to be made, stopped, was too slow or lacks a function. The counts and the three files that differ are those of the report at 1fa255a. One of the three is wean's.

| files | cause | whose |
|---|---|---|
| 1 | the version of OpenSSL is 0: `elab/openssl` | wean |
| 1 | the box has no IPv6: `elab/async_udp_sockets` | the box |
| 1 | the run is root's, who may write a read-only file: `elab/file_not_found` | the box |

For the last two, Lean's own `lean`, called here with the same options, gives the same output, byte for byte, and the same exit 1; what these tests check beyond that point was not compared. For `elab/openssl` it gives the expected output and exit 0.

## The smallest reproducers

**The version of OpenSSL** (`lean_openssl_version` in `wean/Runtime/Toolchain.lean` always answers 0):

```lean
import Lean.Runtime
#eval Lean.openSSLVersion >>> 28
```

Lean: `3`. wean: `0`. Both exit 0.

**No IPv6**:

```lean
import Std.Internal.UV.UDP
import Std.Net.Addr
open Std.Net
#eval show IO Unit from do
  let s ← Std.Internal.UV.UDP.Socket.new
  s.bind (SocketAddress.v6 { addr := .ofParts 0 0 0 0 0 0 0 1, port := 0 })
```

Lean and wean: `4:0: error: unsupported operation (error code: 97, address family not supported)`, exit 1.

**A read-only file is written**:

```lean
#eval show IO Unit from do
  IO.FS.writeFile "readonly.txt" ""
  IO.setAccessRights "readonly.txt" { user := { read := true } }
  try IO.FS.writeFile "readonly.txt" "x"; IO.println "written"
  catch e => IO.println s!"{e}"
```

Lean and wean, as root: `written`, exit 0.

## Left out

Lean's suite does not compile them either: `compile/dep_regions`, `elab_bench/grind_bitvec2`, `elab_bench/riscv-ast`.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 16 minutes for the part, 14 for the setup and the checks (`2` and `1 alike`), 11 of them for `scripts/wasm.sh wean`. The seed has no archive for Linux (404), as the note says. The checks for `library`, `lake` and `package` were not run. The three files above were run again by hand during the last minutes of the part. Every step worked as written.
