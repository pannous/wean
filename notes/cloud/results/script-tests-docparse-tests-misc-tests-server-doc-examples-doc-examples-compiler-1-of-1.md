# script: tests/docparse tests/misc tests/server doc/examples doc/examples/compiler, part 1 of 1

Commit 853ac9c, Linux x86_64, 219 of 219 files, 2026-12-23 15:57:48.

```
    219 alike
```

`WORST`: none seen. No file differs by the judgement of its script and none is left out, so there is no cause to cut down.

## `doc/examples/compiler`

It was left out in the run of 2758b99, where wean had no `leanmake`. It is alike: `leanmake --always-make bin` makes the program with wean's commands, and `./build/bin/test hello world` says `[hello, world]`, exit 0. Run by hand in a fresh folder it says the same with both; Lean's own needs `LEAN_AR=<toolchain>/bin/llvm-ar` there, for `lean.mk` of the release names an archiver by a path of the machine that built it.

## A package with C of its own: `test/backend/foreign.sh`

Run once after both parts, 42 seconds, exit 0. Its whole output:

```
7 alike
```

## What alike hides here

The scripts of `tests/misc` look for some words and the exit code only. Three commands compared in full by hand: the exit codes agree and these texts differ, as at 2758b99:

| command | Lean | wean |
|---|---|---|
| `lean --version`, `-h`, `-z` | `x86_64-unknown-linux-gnu` | `wasm32-unknown-wasi` |
| `lean -h`, `-z` | lists `-j, --threads`, `-s, --tstack`, `--server`, `--worker` | does not list these four |
| `lean -z` | first line `<toolchain>/bin/lean: invalid option -- 'z'` | `lean: invalid option -- z` |

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 12 minutes for the part, wean and lake made anew in it, after the part `lake 1/3` on the same box, whose setup and checks served both. Every step of `notes/cloud/compare.md` worked as written.
