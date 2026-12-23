# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 3 of 3

Commit 86de280, Linux x86_64, 37 of 37 files, 2026-12-23 09:29:34.

```
with-c	lean/tests/lake/tests/externLib	wean: /home/user/wean/data/lean/programs/suite/tests/lake/tests/externLib/ffi/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C 
     32 alike
      4 left-out
      1 with-c
```

`alike` for a folder says only that its script ended with 0 under wean's lake. The four left out are those Lean's suite does not run: `tests/lake/examples/bootstrap`, `tests/lake/tests/toolchain`, `tests/pkg/test_extern`, `tests/pkg/user_ext`.  

`WORST`: none seen. The one cause is a refusal said aloud, not a wrong answer.  

## The cause: a package with C of its own (1)  

`lean/tests/lake/tests/externLib`, as in the last run. Its script stops at its first command, so what follows there was not compared. Smallest, three files, `lake exe m`:  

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

## The box  

`nproc` 4, 16 GB, 12 minutes for the part, wean and lake made anew in it; the setup and its checks served all parts of this box. Every step worked as written. The areas of `lake` now hold `tests/misc_dir`, which the note does not name, so this file has another name than the last run's. `RUNNERS` has no effect on `lake`.  
