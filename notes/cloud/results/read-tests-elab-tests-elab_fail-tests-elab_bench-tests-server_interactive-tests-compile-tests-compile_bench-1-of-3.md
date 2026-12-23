# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit a853803, Linux x86_64, 1250 of 1250 files, 2026-12-23 17:09:27.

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

## The smallest reproducers

There is none: Lean answers the same here.

## The box

4 processors, 16087 MB, `RUNNERS=3`; 19 minutes for the part. `scripts/wasm.sh wean` before it took 10. The seed has no archive for Linux (404), as the note says. The checks of section 2 were first run at once and spoiled each other's `rows.tsv`; run again, each with its own `--results`, both said `1 alike`. Every step of the note worked as written.
