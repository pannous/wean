# script: tests/docparse tests/misc tests/server doc/examples doc/examples/compiler, part 1 of 1

Commit 455e84d, Linux x86_64, 219 of 219 files, 2026-12-22 17:55:04.

```
    218 alike
      1 left-out
```

No file differs by the judgement of its script. The one left out hides a refusal of wean's, below.

## The file left out: `doc/examples/compiler`

Its script is `leanmake --always-make bin`, then `./build/bin/test hello world`. It fails here with both, for different reasons:

- Lean: `lean.mk` of the release names the archiver by a path of the machine that built it, `/home/runner/work/lean4/lean4/build/llvm-host/bin/llvm-ar`, so `make` ends with `Error 127`.
- wean: `leanmake: command not found`, for `data/lean/wean/bin` has none.

With both causes removed by hand (`LEAN_AR=<toolchain>/bin/llvm-ar`; for wean also the toolchain's `leanmake` and `share/` in a folder beside wean's commands) they still answer differently:

```bash
cp lean/doc/examples/compiler/test.lean . && leanmake LEAN_AR=<toolchain>/bin/llvm-ar --always-make bin && ./build/bin/test hello world
```

- Lean: `[hello, world]`, exit 0
- wean: `lean --c`, `leanc -c` and `llvm-ar` succeed, then `leanc -o build/bin/test build/lib/libtest.a.export` says `wean: build/lib/libtest.a.export is no module of Lean, and wean has no part in C`, `make` ends with `Error 1`

`link` in `scripts/wasm.sh` looks for the note in the first line of each input; in an archive made by `llvm-ar` that line is `!<arch>`, and the notes are its members.

## What alike says here

- `tests/docparse` (202 files): the output is compared with the one Lean expects.
- `doc/examples` (7 files): the same; `deBruijn`, `tc` and `widgets` have no expected file and must print nothing.
- `tests/server` (4 files): the script asks for an empty output and exit 0.
- `tests/misc` (5 files): the scripts look for some words and the exit code only. Compared in full by hand, the exit codes agree and these texts differ:

| command | Lean | wean |
|---|---|---|
| `lean --version`, `--v`, `--help`, `-h`, `-z` | `x86_64-unknown-linux-gnu` | `wasm32-unknown-wasi` |
| `lean --help`, `-h`, `-z` | lists `-j, --threads`, `-s, --tstack`, `--server`, `--worker` | does not list these four |
| `lean -z` | first line `…/bin/lean: invalid option -- 'z'` | without this line |
| `lean nofile.lean` | `no such file or directory (error code: 2)` | `uncaught exception: no such file or directory (error code: 2)` |

## The box

4 processors, 16087 MB, 6 minutes for the part (wean and lake made anew in it) and about 5 for the setup and the checks (`#eval 1+1` gives 2, `tests/elab/1018.lean` 1 alike). Every step of the note worked as written; the seed's 404 for Linux came as announced. `RUNNERS` was 3 but has no effect on `script`: `test/backend/compare.sh` reads `AT_ONCE`, which was `nproc`.
