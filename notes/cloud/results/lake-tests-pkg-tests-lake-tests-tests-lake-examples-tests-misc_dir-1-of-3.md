# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 1 of 3

Commit 2758b99, Linux x86_64, 37 of 37 files, 2026-12-23 12:05:48.

```
with-c	lean/tests/lake/tests/8448	wean: /home/user/wean/data/lean/programs/suite/tests/lake/tests/8448/.lake/build/a/a.o is no module of Lean, and wean has no part in C 
     34 alike
      2 left-out
      1 with-c
```

## The cause

One, a refusal that wean says itself (`scripts/wasm.sh link`): an object of C. It is the same as in the run of commit 038737e. This job has no `WORST`.

`lake/tests/8448`: its script stops at `A:shared`, which links `a.o`. What stands after it in the script was not compared.

- wean's lake: `wean: …/.lake/build/a/a.o is no module of Lean, and wean has no part in C`, `- A:shared`, `error: build failed`, exit 1

The smallest, a program:

```lean
-- lakefile.lean, beside M.lean: def main : IO Unit := IO.println "hi"
-- and a.c: int unused_c(void) { return 1; }
import Lake
open System Lake DSL
package t
target a.o pkg : FilePath := do
  buildO (pkg.buildDir / "a.o") (← inputTextFile <| pkg.dir / "a.c") #["-fPIC"] #[] "cc"
lean_exe m where
  root := `M
  moreLinkObjs := #[a.o]
```

`lake build m`

- Lean: `✔ [5/5] Built m:exe`, exit 0, and the program says `hi`
- wean: `wean: …/.lake/build/a.o is no module of Lean, and wean has no part in C`, `- m:exe`, `error: build failed`, exit 1

Left out, as Lean's suite does not run them either: `lake/tests/online`, `pkg/signal`.

## The box

4 processors, 16087 MB, `RUNNERS=4`; 11 minutes for the part, much of it making wean and lake again, after the part `read 1/3` on the same box. `notes/cloud/compare.md` writes no block for the setup of two parts on one box; the checks of both were run once, before the first. Every step worked as written, but for the seed's 404 that the note names.
