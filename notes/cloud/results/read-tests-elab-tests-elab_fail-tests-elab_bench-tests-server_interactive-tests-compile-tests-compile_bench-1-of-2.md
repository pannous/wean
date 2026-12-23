# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 2

Commit 0e930f8, Linux x86_64, 720 of 1875 files, 2026-12-23 22:25:19.

```
differs	lean/tests/elab/async_udp_sockets.lean	exit 1: 0a1 > async_udp_sockets.lean:42:0-42:5: error: unsupported operation (error code: 97, address family not supported) 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
    717 alike
      2 differs
      1 left-out
```
