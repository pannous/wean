# script: tests/docparse tests/misc tests/server doc/examples doc/examples/compiler, part 1 of 1

Commit 86de280, Linux x86_64, 219 of 219 files, 2026-12-23 09:38:21.

```
    218 alike
      1 left-out
```

`WORST`: none seen. No file differs by the judgement of its script. The one left out hides a refusal of wean's.  

## The file left out: `doc/examples/compiler`  

Its script calls `leanmake`. It fails here with both, for different reasons:  

- Lean: `lean.mk` of the release names an archiver by a path of the machine that built it: `make` ends with `Error 127`.  
- wean: `leanmake: command not found`, for `data/lean/wean/bin` has none.  

With both causes removed by hand (`LEAN_AR` given; for wean the toolchain's `leanmake` and `share/` in a folder beside wean's commands) they still answer differently, as in the last run:  

```bash
cp lean/doc/examples/compiler/test.lean . && leanmake LEAN_AR=<toolchain>/bin/llvm-ar --always-make bin && ./build/bin/test hello world
```

- Lean: `[hello, world]`, exit 0  
- wean: `leanc -o build/bin/test build/lib/libtest.a.export` says `wean: build/lib/libtest.a.export is no module of Lean, and wean has no part in C`, `make` ends with `Error 1`  

## What alike hides here  

The scripts of `tests/misc` look for some words and the exit code only. Compared in full by hand, the exit codes agree and these texts differ, as in the last run:  

| command | Lean | wean |  
|---|---|---|  
| `lean --version`, `-h`, `-z` | `x86_64-unknown-linux-gnu` | `wasm32-unknown-wasi` |  
| `lean -h`, `-z` | lists `-j, --threads`, `-s, --tstack`, `--server`, `--worker` | does not list these four |  
| `lean -z` | first line `…/bin/lean: invalid option -- 'z'` | without this line |  
| `lean nofile.lean` | `no such file or directory (error code: 2)` | `uncaught exception: no such file or directory (error code: 2)` |  

## The box  

`nproc` 4, 16 GB, 9 minutes for the part, wean and lake made anew in it. Every step worked as written; `RUNNERS` has no effect on `script`.  
