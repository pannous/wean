# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 3 of 3

Not started: a check of section 2 of notes/cloud/compare.md gave another answer. No test of the part was run, so there are no counts.

Commit 9288fb3, Linux x86_64, seed wean-seed-2026-12-22-6a13426f, wasmtime 51.0.1.

## What the checks said

With PATH as `/etc/profile.d/wap-toolchain.sh` sets it:

```
$ bash scripts/wasm.sh wean
uncaught exception: unknown module prefix 'Lean'

No directory 'Lean' or file 'Lean.olean' in the search path entries:
/home/user/wean/data/lean/runtime
/home/user/wean/data/lean/programs
/opt/wap-toolchain/lean/lib/lean
$ echo '#eval 1+1' | data/lean/wean/bin/lean --stdin
data/lean/wean/bin/lean: No such file or directory
$ bash test/backend/compare.sh lean/tests/elab/1018.lean
      1 alike
```

## Causes

1. `wean/Backend/Main.lean:19` finds its library by `findSysroot`, which asks the `lean` that is first in PATH. On the box that is `/opt/wap-toolchain/lean/bin/lean`, whose archive holds only Init. `scripts/wasm.sh` names the full toolchain in `~/.elan` for `lean` and `lake`, but does not pass it on to `backend`.
2. The last `1 alike` is false: wean had not been built. `test/backend/compare.sh` puts `data/lean/wean/bin` before PATH and calls plain `lean`; when wean is missing there, the next `lean` in PATH is Lean itself, which then answers for wean. `compare.sh` builds only the backend, not wean, so it does not notice. `test/part.sh` does stop when `wasm.sh wean` fails.

## Tried for diagnosis

With the full toolchain first in PATH, nothing else changed:

```
$ export PATH=$HOME/.elan/toolchains/leanprover--lean4---v4.34.1/bin:$PATH
$ bash scripts/wasm.sh wean                                    # 69 s, no error
$ echo '#eval 1+1' | data/lean/wean/bin/lean --stdin
2
$ bash test/backend/compare.sh lean/tests/elab/1018.lean
      1 alike
```

These are the answers section 2 asks for, so that line in the note's section 2, or the same folder put in PATH by `scripts/wasm.sh`, should let the part run. For the second cause, `compare.sh` should call wean by its full path and refuse when it is not there.

## The box

4 cores, 15 GB of memory, 4 minutes. The seed has no Linux archive (404), as the note says; its native wap was built here.
