# lake: tests/pkg tests/lake/tests tests/lake/examples, part 1 of 3

Commit af1525d, Linux x86_64, 36 of 36 files, 2026-12-22 17:57:11.

```
with-c	lean/tests/lake/tests/8448	wean: /home/user/wean/data/lean/programs/tests/lake/tests/8448/.lake/build/a/a.o is no module of Lean, and wean has no part in C 
     33 alike
      2 left-out
      1 with-c
```

## The cause

One, a refusal that wean says itself (`scripts/wasm.sh link`): an object of C.

`lake/tests/8448`: `lake build`, the first command of its script, stops at `A:shared`, which links `a.o`. What stands after it in the script (`lean B.lean`, `C.lean`, `D.lean`, each expected to say 2) was not compared.

- Lean's lake: `✔ [7/9] Built A:shared`, `Build completed successfully (9 jobs).`
- wean's: `✖ [7/9] Building A:shared`, `wean: …/.lake/build/a/a.o is no module of Lean, and wean has no part in C`, `error: build failed`, exit 1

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
- wean: `✖ [5/5] Building m:exe`, `wean: …/.lake/build/a.o is no module of Lean, and wean has no part in C`, `error: build failed`, exit 1

Left out, as Lean's suite does not run them either: `lake/tests/online`, `pkg/signal`.

## The box

4 processors, 16 GB, 9 minutes; the setup and the checks 7. The seed has no archive for Linux (404), as the note says. Every other step worked as written.
