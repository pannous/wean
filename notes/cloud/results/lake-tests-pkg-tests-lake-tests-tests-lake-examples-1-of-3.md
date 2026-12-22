# lake: tests/pkg tests/lake/tests tests/lake/examples, part 1 of 3

Commit c6b27f2, Linux x86_64, 36 of 36 files, 2026-12-22 17:15:54.

```
differs	lean/tests/lake/examples/precompile	exit 1: - Foo.Hello:dynlib error: build failed + rm -rf /tmp/lean4-test-suite.eheC9Hny4j 
differs	lean/tests/lake/tests/8448	exit 1: - A:shared error: build failed Lake exited with code 1 
differs	lean/tests/lake/tests/buildArgs	exit 1: - Hello:shared error: build failed Lake exited with code 1 
differs	lean/tests/lake/tests/cache	exit 1: - Test.Imported:dynlib error: build failed Lake exited with code 1 
differs	lean/tests/lake/tests/kinds	exit 1: - Lib:shared error: build failed FAILURE: Lake exited with code 1 
differs	lean/tests/lake/tests/targets	exit 1: - Foo:shared - Bar:shared error: build failed 
     28 alike
      6 differs
      2 left-out
```

## The causes

Both are refusals that wean says itself (`scripts/wasm.sh link`): no answer of wean's was wrong. A script ends at its first failure, so what stands after the named command was not compared.

### 1. A shared library (5)

| folder | the command that failed | target |
|---|---|---|
| `lake/tests/buildArgs` | `lake build +Hello:dynlib Hello:shared hello -R` | `Hello:dynlib`, `Hello:shared` |
| `lake/tests/cache` | `lake build test:exe Test:static Test:shared +Test:dynlib +Test:o.export +Test:o.noexport +Module` | `Test:shared`, `Test.Imported:dynlib` |
| `lake/tests/kinds` | `lake query-kind Lib:shared` | `Lib:shared` |
| `lake/tests/targets` | `lake build Foo:shared Bar` | `Foo:shared`, `Bar:shared` |
| `lake/examples/precompile` | `lake -d bar build` | `Foo.Hello:dynlib` |

The first four ask for the library itself; the last needs it by `precompileModules`.

```toml
# lakefile.toml, beside A.lean: def a := 1
name = "t"
[[lean_lib]]
name = "A"
```

`lake build A:shared`

- Lean: `✔ [4/4] Built A:shared`, `Build completed successfully (4 jobs).`, exit 0
- wean: `✖ [4/4] Building A:shared`, `wean: …/libt_A.so would be a library that a running program loads, which wean cannot make`, `error: build failed`, exit 1

With `precompileModules = true` on `A`, and a second `[[lean_lib]]` `B` whose `B.lean` is `import A`, `lake build B` ends the same way: Lean exit 0, wean stops at `A:shared` with exit 1 and `B` is not built.

### 2. An object of C (1)

`lake/tests/8448`: `lake build`, the first command of its script, stops at `A:shared`, which links `a.o`. It would also meet cause 1, as `A` has `precompileModules`; the object is refused first. Alone, in a program:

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

- Lean: `✔ [5/5] Built m:exe`, exit 0
- wean: `✖ [5/5] Building m:exe`, `wean: …/a.o is no module of Lean, and wean has no part in C`, `error: build failed`, exit 1

## What alike says here

The script ended with 0 under wean's lake; Lean's lake is run only where wean's fails, and the outputs are not compared. `lake/tests/llvm-bitcode-gen` is alike without a test: the script skips itself, as `lean` has no LLVM backend. The two left out, `lake/tests/online` and `pkg/signal`, are not run by Lean's suite either.

`pkg/exe_private_lean_import` is alike, its `main:exe` took 102 s to make, with four folders at once.

## The box

4 processors, 16087 MB, 8 minutes for the part (wean and lake made anew in it) and about 8 for the setup and checks. Nothing of the note failed; the check of `Init/Core.lean`, for `library` only, was not run. `RUNNERS` has no effect on `lake`: `test/backend/compare.sh` reads `AT_ONCE`, which is `nproc` by default.
