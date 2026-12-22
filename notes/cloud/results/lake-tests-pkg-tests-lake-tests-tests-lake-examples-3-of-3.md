# lake: tests/pkg tests/lake/tests tests/lake/examples, part 3 of 3

Commit af1525d, Linux x86_64, 36 of 36 files, 2026-12-22 17:57:55.

```
with-c	lean/tests/lake/tests/externLib	wean: /home/user/wean/data/lean/programs/tests/lake/tests/externLib/ffi/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C 
     31 alike
      4 left-out
      1 with-c
```

`alike` for a folder says only that its script ended with 0 under wean's lake. The four left out are those Lean's suite does not run: `tests/lake/examples/bootstrap`, `tests/lake/tests/toolchain`, `tests/pkg/test_extern`, `tests/pkg/user_ext`.

`WORST`: none seen. The one cause is a refusal said aloud, not a wrong answer.

## The cause: a package with C of its own (1)

`lean/tests/lake/tests/externLib`. The script stops at its first command, so all five were run alone, each in a fresh copy of the folder, by both lakes. Lean's ends each with 0, wean's each with 1:

| command | Lean | wean |
|---|---|---|
| `lake -d ffi -v exe test` | `Built test:exe`, `3` | `Building test:exe` fails |
| `lake -v build Test` | `info: Test.lean:3:0: 7`, `Build completed successfully (12 jobs).` | `libleanffi.static:shared` fails |
| `lake -v exe test` | `Built test:exe`, `3` | `Building test:exe` fails |
| `lake -v build test` | `Build completed successfully (10 jobs).` | `Building test:exe` fails |
| `lake -v -d ffi build test` | `Build completed successfully (9 jobs).` | `Building test:exe` fails |

The last two are those of the script's `test_not_pat`; neither lake prints `load-dynlib` or `plugin` there. Where a program is linked, wean says:

```
wean: …/ffi/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C
error: external command '…/data/lean/wean/bin/clang' exited with code 1
Some required targets logged failures:
- test:exe
error: build failed
```

Smallest, three files, `lake exe m`:

```lean
-- lakefile.lean
import Lake
open System Lake DSL
package p
lean_exe m
extern_lib l pkg := do
  let o ← buildO (pkg.buildDir / "f.o") (← inputTextFile (pkg.dir / "f.c")) #[] #["-fPIC"] "cc"
  buildStaticLib (pkg.staticLibDir / nameToStaticLib "l") #[o]
-- m.lean
@[extern "my_add"] opaque myAdd : UInt32 → UInt32 → UInt32
def main : IO Unit := IO.println (myAdd 1 2)
```

```c
// f.c
#include <stdint.h>
uint32_t my_add(uint32_t a, uint32_t b) { return a + b; }
```

- Lean: `✔ [6/6] Built m:exe`, `3`, exit 0
- wean: `✖ [6/6] Building m:exe`, `wean: …/libl.a is no module of Lean, and wean has no part in C`, exit 1

## A module precompiled as a shared library

`lean/tests/lake/tests/precompileModules-importLake` is alike. Its smallest form, a package with `precompileModules = true` whose module `A` imports its module `A.B`, builds by `lake build A` under both lakes: `Built A.B:dynlib`, `Build completed successfully (6 jobs).`, exit 0.

## The box

4 processors, 16087 MB, the setup and its checks 9 minutes, the part 9. All checks before the part were alike. Every step of the note worked as written; `RUNNERS` has no effect on `lake`, as `test/backend/compare.sh` reads `AT_ONCE`, which is `nproc` by default.
