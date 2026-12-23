# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit 475a61d, Linux x86_64, 1250 of 1250 files, 2026-12-23 20:47:13.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
   1246 alike
      2 differs
      2 left-out
```

## The causes

Neither of the 2 files that are not alike differs because of wean: Lean's own binary, called here with the same options, gives the same output, byte for byte, and the same exit. This job has no `WORST`.

| files | cause | whose |
|---|---|---|
| 1 | no name server is reached: `async_dns` | the box |
| 1 | root may write a read-only file: `file_not_found` | the box |

The 2 left out, `compile/dep_regions` and `elab_bench/bv_decide_mod`, are marked in Lean's suite as not to be compiled.

## The smallest reproducers

There is none: Lean answers the same here.

## The box

4 processors, 16087 MB, `RUNNERS=3`; 21 minutes for the part, 11 of them for `scripts/wasm.sh wean`, which `test/part.sh` runs again though the setup had just made the same command (12 minutes there). The seed has no archive for Linux (404), as the note says. The two checks of section 2 were run at once, each with its own `--results`; both said `1 alike`. Every step of the note worked as written.
