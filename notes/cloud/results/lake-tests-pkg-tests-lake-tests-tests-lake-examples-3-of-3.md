# lake: tests/pkg tests/lake/tests tests/lake/examples, part 3 of 3

Commit c6b27f2, Linux x86_64, 36 of 36 files, 2026-12-22 17:15:42.

```
differs	lean/tests/lake/tests/externLib	exit 1: - test:exe error: build failed Lake exited with code 1 
differs	lean/tests/lake/tests/precompileModules-importLake	exit 1: - Foo.ImportLake:dynlib error: build failed Lake exited with code 1 
     30 alike
      2 differs
      4 left-out
```

`alike` for a folder says only that its script ended with 0 under wean's lake. The four left out are those Lean's suite does not run: `tests/lake/examples/bootstrap`, `tests/lake/tests/toolchain`, `tests/pkg/test_extern`, `tests/pkg/user_ext`.

## The causes

Both are refusals that `scripts/wasm.sh link` says aloud; no wrong answer was seen. Lean's own lake passes both folders on this box.

### 1. A library of C is linked into a program (1)

`lean/tests/lake/tests/externLib`, its first command `lake -d ffi -v exe test`. Last lines:

- Lean, `lake exe test` in the outer folder: `✔ [10/10] Built test:exe`, then `3`
- wean: `wean: …/ffi/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C`, `- test:exe`, `error: build failed`, exit 1

The script stops there, so its later commands were tried alone, each in a fresh copy of the folder. `lake build Test` fails too, at `libleanffi.static:shared` with the same words (Lean: `info: Test.lean:3:0: 7`), and so does `lake exe test`. The two `test_not_pat` commands at its end build the same program and were not tried afresh.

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

### 2. A module precompiled as a shared library (1)

`lean/tests/lake/tests/precompileModules-importLake`, its only command `lake -v build Foo`. Last lines:

- Lean: `✔ [6/6] Ran «precompileModules-importLake»/Foo:default`, `Build completed successfully (6 jobs).`
- wean: `wean: …/precompileModules_x2dimportLake_Foo_ImportLake.so would be a library that a running program loads, which wean cannot make`, `- Foo.ImportLake:dynlib`, `error: build failed`, exit 1

The import of Lake plays no part. Smallest, `lake build A`:

```
lakefile.toml   name = "p"
                precompileModules = true
                [[lean_lib]]
                name = "A"
A.lean          import A.B
A/B.lean        def b := 1
```

- Lean: `✔ [4/6] Built A.B:dynlib`, `Build completed successfully (6 jobs).`, exit 0
- wean: `✖ [4/6] Building A.B:dynlib`, `wean: …/p_A_B.so would be a library that a running program loads, which wean cannot make`, exit 1

With `A.lean` alone, importing nothing of the package, both build it: a library is made only of a module that another imports.

## The box

4 processors, 16087 MB, the setup and its checks 7 minutes, the part 8. All checks before the part were alike. Every step of the note worked as written; `RUNNERS` has no effect on `lake`, as `test/backend/compare.sh` reads `AT_ONCE`, which is `nproc` by default.
