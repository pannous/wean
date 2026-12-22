# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3

Commit 9288fb3, Linux x86_64. **The part was not started: no file was compared.** The setup of section 2 fails as written.

## The step that fails

`. /etc/profile.d/wap-toolchain.sh && bash scripts/wasm.sh wean`, exit 1 after 33 s, its whole output:

```
uncaught exception: unknown module prefix 'Lean'

No directory 'Lean' or file 'Lean.olean' in the search path entries:
/home/user/wean/data/lean/runtime
/home/user/wean/data/lean/programs
/opt/wap-toolchain/lean/lib/lean
```

`echo '#eval 1+1' | data/lean/wean/bin/lean --stdin` then answers `No such file or directory` (exit 127).

## Cause

`wean/Backend/Main.lean:19` finds the library by `findSysroot`, which asks the first `lean` of PATH. `wap-toolchain.sh` puts wap's own there, `/opt/wap-toolchain/lean`, whose archive holds only Init. `scripts/wasm.sh` calls Lean 4.34.1 by its full path in `~/.elan`, but the backend it starts does not get that path.

Tried only to confirm the cause: with `$HOME/.elan/toolchains/leanprover--lean4---v4.34.1/bin` first in PATH the build succeeds (61 s), `#eval 1+1` gives `2`, and `1018.lean` is `1 alike`. No other difference of the box was seen.

Two ways to mend it: `scripts/wasm.sh` puts its `$bin` first in PATH for the backend, or the backend takes the library's place as an argument. `test/parser/Syntax.lean:72` and `test/kernel/Alone.lean:45` call `findSysroot` too; whether they are affected was not tried.

## A false `alike`

After the failed build, `bash test/backend/compare.sh lean/tests/elab/1018.lean` still said `1 alike`, exit 0. `data/lean/wean/bin/lean` did not exist, so `lean` was the next one of PATH, `/opt/wap-toolchain/lean/bin/lean`: Lean was compared with itself. `compare.sh` runs `wasm.sh build`, which does not make the command `wean`, and does not check that the command is there. `test/part.sh` is safe from this, as it stops when `wasm.sh wean` fails; `compare.sh` called alone is not. It should refuse when `data/lean/wean/bin/lean` is missing.

## The box

nproc 4, 16 GB of memory, wasmtime 51.0.1. The seed's 404 for a Linux archive came as the note foretells. Every other step of the setup worked as written.
