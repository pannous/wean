# lake: tests/pkg tests/lake/tests tests/lake/examples, part 2 of 3

Commit c6b27f2, Linux x86_64, 36 of 36 files, 2026-12-22 17:16:38.

```
differs	lean/tests/lake/examples/ffi	exit 1: - app:exe error: build failed + rm -rf /tmp/lean4-test-suite.qYHEi1wNC5 
differs	lean/tests/lake/examples/reverse-ffi	exit 2: error: build failed make: *** [Makefile:10: lake] Error 1 + rm -rf /tmp/lean4-test-suite.WeeUKVMTuW 
differs	lean/tests/lake/tests/lean	exit 1: Lake exited with code 1 ? grep -F "Hello from the library foo!" No match found 
differs	lean/tests/lake/tests/precompileLink	exit 1: - FooDepDep:shared error: build failed Lake exited with code 1 
differs	lean/tests/pkg/def_clash	exit 1: - TestUse:exe error: build failed TEST FAILED: Expected command to succeed, got exit code 1 
differs	lean/tests/pkg/leanchecker	exit 1: [31m-  False[0m [32m+could not execute external process 'leanchecker'[0m TEST FAILED: Unexpected output 
differs	lean/tests/pkg/user_plugin	exit 1: - UserPlugin:shared - UserEnvPlugin:shared error: build failed 
     29 alike
      7 differs
```

## The causes

| cause | folders | first command that failed |
|---|---|---|
| no shared library can be made | `tests/lake/tests/lean`, `tests/lake/tests/precompileLink`, `tests/pkg/user_plugin`, `tests/lake/examples/reverse-ffi` | `lake lean Test.lean`; `lake -v build LakeTest`; `lake build`; `make run` |
| no C can be linked | `tests/lake/examples/ffi` | `lake -d app build -v` |
| a program's modules are all imported into one environment | `tests/pkg/def_clash` | `lake exe TestUse` |
| there is no `leanchecker` beside wean | `tests/pkg/leanchecker` | `lake env leanchecker LeanCheckerTests.AddFalse` |
| `--run <file>` after a file gives the program that file's name too | hidden in `tests/lake/tests/lean` behind the first cause | `lake lean Test.lean -- --run Test.lean Bob` |

`WORST`: none seen. The checker's test, which holds false proofs, stops before its first verdict, so it was run by hand (below): wean refuses what Lean refuses.

`tests/lake/tests/lock` is alike only because Lean's script skips itself (`lock file currently disabled; skipping test`).

The first two causes are refused loudly, with the file. The third is refused loudly too, but of a program that Lean makes. The last gives a wrong answer silently.

### No shared library can be made

`lakefile.toml`, with `A.lean` of `def a := 1`:

```toml
name = "t"
[[lean_lib]]
name = "A"
```

`lake build A:shared`. Lean: `Built A:shared`, exit 0. wean, exit 1:

```
wean: …/.lake/build/lib/libt_A.so would be a library that a running program loads, which wean cannot make
- A:shared
error: build failed
```

With `precompileModules = true` in the library and a `B.lean` of `import A` and `#eval a`, `lake lean B.lean` prints `1` with Lean and fails with wean in the same way. No program needs the library there: it only makes the evaluation faster.

Without `precompileModules`, the script of `tests/lake/tests/lean` passes with wean but for the `--run` line below. What stands behind the first failure in the other three folders was not tried.

### No C can be linked

`lakefile.lean`:

```lean
import Lake
open Lake DSL System
package t
@[default_target] lean_exe m where root := `M
target f.o pkg : FilePath := do
  buildO (pkg.buildDir / "f.o") (← inputTextFile <| pkg.dir / "f.c") #[] #["-fPIC"] "cc"
extern_lib f pkg := do buildStaticLib (pkg.staticLibDir / nameToStaticLib "f") #[← f.o.fetch]
```

`f.c`: `#include <stdint.h>` and `uint32_t f(uint32_t x) { return x + 1; }`. `M.lean`:

```lean
@[extern "f"] opaque f : UInt32 → UInt32
def main : IO Unit := IO.println (f 1)
```

`lake exe m`. Lean: `2`. wean, exit 1: `wean: …/libf.a is no module of Lean, and wean has no part in C`.

### A program's modules are all imported into one environment

Two packages `p` and `q`, each with a module that defines `foo`; no module sees both:

```lean
-- p/P.lean (q/Q.lean the same with "q")
module
public def foo := "p"
-- UseP.lean (UseQ.lean the same with Q)
module
import P
public def useP := foo
-- M.lean
module
import UseP
import UseQ
public def main : IO Unit := IO.println (useP ++ useQ)
```

`lake exe M`. Lean: `pq`. wean, exit 1, when it links:

```
uncaught exception: import Q failed, environment already contains 'foo' from P
```

Lean's symbols carry the package (`lp_test_bar`), so it refuses only two of one name in one package. That stage of the test, `lake build TestLocalUse`, was run by hand: both fail, wean with `environment already contains 'bar' from Test.BarA`, without the `lp_test_bar` that the test looks for.

### There is no `leanchecker` beside wean

Any package: `lake env leanchecker A`. Lean: exit 0. wean, exit 255: `could not execute external process 'leanchecker'`. `scripts/wasm.sh lake` places `lake` and `leanir`, not this one.

The backend makes it as it stands: `data/lean/bin/backend LeanChecker <file>.wasm`, then `data/host/host compile`; nobody provides `lean_dynlib_load`, `lean_dynlib_get` and `lean_dynlib_symbol_run_as_init`, which it did not call. Run so on the ten modules of the test as wean's lake built them, exit code and output are the same as those of Lean's `leanchecker`: it refuses `AddFalse`, `AddFalseConstructor`, `ReplaceAxiom` and `PrivateConflictC` (with `--fresh`), and accepts the other six.

### `--run <file>` after a file gives the program that file's name too

`A.lean`:

```lean
def main (a : List String) : IO Unit := IO.println a
```

| command | Lean | wean |
|---|---|---|
| `lean --run A.lean Bob` | `[Bob]` | `[Bob]` |
| `lean A.lean --run A.lean Bob` | `[Bob]` | `[A.lean, Bob]` |
| `lean A.lean --run Bob` | `no such file or directory (error code: 2)`, `file: Bob` | `[Bob]` |

So in Lean the word after `--run` is the file, whatever stood before it. `wean/Command.lean:125` appends it and the rest to the files already named (`asked.files ++ rest`), which looks like the cause; no change was tried.

## The box

4 cores, 16 GB, no swap. Setup 3 minutes, build and checks 4.5, the part 9.5 (of which about 4 build wean and lake again), 20 in all with the reproducers. Every step worked as written. The box has python3 of 3.11 or later and curl with `--aws-sigv4`, so `cacheTransfer` ran in full.
