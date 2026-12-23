# script: tests/docparse tests/misc tests/server doc/examples doc/examples/compiler, part 1 of 1

Commit 86de280, Linux x86_64, 219 of 219 files, 2026-12-23 09:45:56.

```
    218 alike
      1 left-out
```

No file differs by the judgement of its script. The one left out hides a refusal of wean's, the same as in the last run (455e84d).

## The file left out: `doc/examples/compiler`

Its script is `leanmake --always-make bin`, then `./build/bin/test hello world`. It fails here with both, for different reasons:

- Lean: `lean.mk` of the release names the archiver by a path of the machine that built it, `/home/runner/work/lean4/lean4/build/llvm-host/bin/llvm-ar`, so `make` ends with `Error 127`.
- wean: `leanmake: command not found`, for `data/lean/wean/bin` has none.

With both causes removed by hand (`LEAN_AR=<toolchain>/bin/llvm-ar`; for wean also the toolchain's `leanmake` and `share/` in a folder beside wean's commands) they still answer differently:

```bash
cp lean/doc/examples/compiler/test.lean . && leanmake LEAN_AR=<toolchain>/bin/llvm-ar --always-make bin && ./build/bin/test hello world
```

- Lean: `[hello, world]`, exit 0
- wean: `leanc -o build/bin/test build/lib/libtest.a.export` says `wean: build/lib/libtest.a.export is no module of Lean, and wean has no part in C`, `make` ends with `Error 1`

`link` in `scripts/wasm.sh` looks for the note in the first line of each input; in an archive made by `llvm-ar` that line is `!<arch>`, and the notes are its members.

## Texts that differ in files counted alike

The scripts of `tests/misc` look for some words and the exit code only. These commands, compared in full, end with the same code and say something else:

| command | Lean | wean |
|---|---|---|
| `lean --version`, `--help`, `-z` | `x86_64-unknown-linux-gnu` | `wasm32-unknown-wasi` |
| `lean --help`, `-z` | lists `-j, --threads`, `-s, --tstack`, `--server`, `--worker` | does not list these four |
| `lean -z` | first line `…/bin/lean: invalid option -- 'z'` | without this line |
| `lean nofile.lean` | `no such file or directory (error code: 2)` | `uncaught exception: no such file or directory (error code: 2)` |

## The box

`nproc` 4, 16087 MB, 12 minutes for the part (wean and lake made anew in it); setup and checks shared with `read` 3 of 3. Every step worked as written.
