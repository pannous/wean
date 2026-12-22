# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 2 of 3

Commit 9288fb3, Linux x86_64. The part was not started: the first check of section 2 fails, so no file was compared.

## What fails

`bash scripts/wasm.sh wean` ends with exit 1 after 38 s, in the step that makes `wean/Command.lean` a program:

```
uncaught exception: unknown module prefix 'Lean'

No directory 'Lean' or file 'Lean.olean' in the search path entries:
/home/user/wean/data/lean/runtime
/home/user/wean/data/lean/programs
/opt/wap-toolchain/lean/lib/lean
```

## Why

`wean/Backend/Main.lean:19` finds the library by `initSearchPath (← findSysroot)`, which asks the first `lean` in `PATH`. After `. /etc/profile.d/wap-toolchain.sh` that is `/opt/wap-toolchain/lean/bin/lean`: the same 4.34.1, but with the Init library only, and `wean/Command.lean` imports `Lean`. `scripts/wasm.sh` takes `lean` and `lake` from the full toolchain in `~/.elan` by path, but calls `data/lean/bin/backend` with `PATH` as it is.

## What was tried to be sure of it

With the full toolchain first, in the shell of the checks only:

```bash
. /etc/profile.d/wap-toolchain.sh
export PATH=$HOME/.elan/toolchains/leanprover--lean4---v4.34.1/bin:$PATH
```

- `bash scripts/wasm.sh wean`: exit 0, 61 s
- `echo '#eval 1+1' | data/lean/wean/bin/lean --stdin`: `2`
- `bash test/backend/compare.sh lean/tests/elab/1018.lean`: `1 alike`

So nothing else stood in the way of these checks. Either `scripts/wasm.sh` puts its `$bin` first in `PATH` for the backend, or the note does for the job `read`; the other parts of `read` meet the same on such a box.

## The box

4 cores, 15 GB of memory, about 7 minutes. wasmtime 51.0.1. All steps of section 1 worked as written; the seed's 404 for a Linux archive is the one the note names.
