# read: tests/elab tests/elab_fail tests/elab_bench tests/server_interactive tests/compile tests/compile_bench, part 1 of 3

Commit 2758b99, Linux x86_64, 1250 of 1250 files, 2026-12-23 11:52:51.

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
not-made	lean/tests/compile/expr.lean	exit 137 of 600 s at most: /home/user/wean/scripts/wasm.sh: line 127:  4959 Killed                  "$host" compile "$2.wasm" "$2.cwasm" 
   1245 alike
      2 differs
      2 left-out
      1 not-made
```

## The causes

None of the 3 files that are not alike differs because of wean: 2 are the box's and 1 is short of memory. This job has no `WORST`.

| files | cause | whose |
|---|---|---|
| 1 | the system stopped the host's compiler for want of memory, four tests at once: `expr` is alike when run again beside five short runs of `lean` | the box |
| 1 | no name server is reached: `async_dns` | the box: Lean, called with the same options, gives the same two errors |
| 1 | root may write a read-only file: `file_not_found` | the box: Lean, called with the same options, gives the same errors |

The 2 left out, `dep_regions` and `bv_decide_mod`, are marked in Lean's suite as not to be run.

## The smallest reproducers

Of the three rows there is none: Lean answers the same here. The one that the run of commit 038737e left, `h.read 4294967296` of an empty file, gives Lean's `0` now.

## The box

4 processors, 16087 MB, `RUNNERS=4`; 22 minutes for the part, of which about 6 make wean again and the first batch. The checks before took 11, most of them `scripts/wasm.sh wean` (7) and `lake` (4). Making a program that holds all of Lean does not fit four times in 16 GB. The seed has no archive for Linux (404), as the note says. Every other step worked as written.
