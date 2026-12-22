# lake: tests/pkg tests/lake/tests tests/lake/examples, part 2 of 3

Commit af1525d, Linux x86_64, 36 of 36 files, 2026-12-22 17:59:31.

```
differs	lean/tests/pkg/def_clash	exit 1: - TestUse:exe error: build failed TEST FAILED: Expected command to succeed, got exit code 1 
with-c	lean/tests/lake/examples/ffi	wean: /home/user/wean/data/lean/programs/tests/lake/examples/ffi/lib/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C 
with-c	lean/tests/lake/examples/reverse-ffi	 
     33 alike
      1 differs
      2 with-c
```

## The causes

| cause | folders | first command that failed |
|---|---|---|
| a program's modules are all imported into one environment | `tests/pkg/def_clash` | `lake exe TestUse` |
| no C can be linked | `tests/lake/examples/ffi` | `lake -d app build -v` |
| a library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |

`WORST`: none. `tests/pkg/leanchecker`, which holds false proofs, is alike: wean's `leanchecker` refuses what Lean's refuses.

All three are refused with an error; none gives a wrong answer silently. In `reverse-ffi` the error is that of the box's linker, not wean's own words, so the row above has no detail.

`tests/lake/tests/lock` is alike only because Lean's script skips itself (`lock file currently disabled; skipping test`).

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

`lake exe M`. Lean: `pq`, exit 0. wean, exit 1, when it links:

```
uncaught exception: import Q failed, environment already contains 'foo' from P
```

The next stage of the test, two modules of one package that both define `bar`, was run by hand in the same form. Both refuse: Lean with `duplicate symbol: lp_test_bar`, wean with `import BarB failed, environment already contains 'bar' from BarA`. The test looks for `lp_test_bar`, so it would still differ there.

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

### A library of wean's is no library for C's linker

The folder's `lake --dir=lib build` ends well with `Built RFFI:shared`. Its `main.c` is then linked with that library by `cc`:

```
/usr/bin/ld:lib/.lake/build/lib/librffi_RFFI.so: file format not recognized; treating as linker script
/usr/bin/ld:lib/.lake/build/lib/librffi_RFFI.so:1: syntax error
```

The library is a list of modules behind wean's first line. Lean's own lake was not run here on this folder or on `ffi`: the comparison does not for folders that hold C. This case was not cut down further.

## The box

4 cores, 16 GB, no swap. Setup 2 minutes, build and checks 5, the part 11 (of which part builds wean and lake again). Every step worked as written; the seed's 404 for a Linux archive came as foretold. Small reproducers ran beside the part.
