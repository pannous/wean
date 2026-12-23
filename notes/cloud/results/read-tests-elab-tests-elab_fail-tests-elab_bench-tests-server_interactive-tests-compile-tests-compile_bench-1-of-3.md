# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit 038737e, Linux x86_64, 1250 of 1250 files, 2026-12-23 10:44:22.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
not-made	lean/tests/compile/link_lake.lean	exit 137 of 600 s at most: /home/user/wean/scripts/wasm.sh: line 127:  5267 Killed                  "$host" compile "$2.wasm" "$2.cwasm" 
   1245 alike
      2 differs
      2 left-out
      1 not-made
```

## The causes

None of the 3 files that are not alike differs because of wean: 2 are the box's and 1 is short of memory. This job has no `WORST`.

`file_read_overflow` and `kernel_maxheartbeats`, not alike in the run of commit 5eee666, are alike now.

| files | cause | whose |
|---|---|---|
| 1 | the system stopped the host's compiler for want of memory (4.7 GB in one process, four tests at once): `link_lake` is alike when run again with only the build of the next part beside it | the box |
| 1 | no name server is reached: `async_dns` | the box: Lean gives the same two errors |
| 1 | root may write a read-only file: `file_not_found` | the box: Lean gives the same errors |

The 2 left out, `dep_regions` and `bv_decide_mod`, are marked in Lean's suite as not to be run.

## The smallest reproducers

Of the three rows there is none: Lean answers the same here. The two reproducers of the kernel's heartbeats in the earlier report now give Lean's answers (`(kernel) deterministic timeout`, `timeout`), and `h.read (0 - 1)` and `IO.getRandomBytes (0 - 1)` give its error.

### A large count of bytes of a short file

No test of this part holds it; it is what is left of the earlier report's `file_read_overflow`. `lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

```lean
#eval show IO Unit from do
  let (h, _) ← IO.FS.createTempFile
  try IO.println (← h.read 4294967296).size catch e => IO.println e
```

- lean: `0`
- wean: `resource exhausted (error code: 12, not enough memory)`

The same with `4294967295`.

## The box

4 processors, 16087 MB, `RUNNERS=4`; 41 minutes for the part, of which about 9 make wean again and the first batch. The setup and the checks before took 29, most of it `scripts/wasm.sh wean` and `lake` (25). Making a program that holds all of Lean took 4.7 GB, so four at once do not fit in 16 GB. The seed has no archive for Linux (404), as the note says. Every other step worked as written.
