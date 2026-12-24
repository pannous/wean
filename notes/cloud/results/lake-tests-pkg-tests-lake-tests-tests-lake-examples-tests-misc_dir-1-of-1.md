# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 1 of 1

Commit 9a9767b, Linux x86_64, 111 of 111 files, 2026-12-24 08:30:59.

```
with-c	lean/tests/lake/examples/ffi	 
with-c	lean/tests/lake/examples/reverse-ffi	 
with-c	lean/tests/misc_dir/rc_sticky	wean: no module of Lean among rc_sticky.c, and wean has no part in C 
    102 alike
      6 left-out
      3 with-c
```

## The causes

| cause | folder | first command that failed |
|---|---|---|
| a function of the package's C works on Lean's objects | `tests/lake/examples/ffi` | `lake exe -d lib standalone` |
| a shared library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |
| `leanc` takes no C | `tests/misc_dir/rc_sticky` | `leanc -o rc_sticky.produced rc_sticky.c` |

`WORST`: none, and no row `differs`. In these three folders wean fails where Lean succeeds. Under wean each ends with an error, none with a wrong answer. `alike` for a folder says only that its script ended with 0 under wean's lake; `tests/lake/tests/lock` skips itself. The answers below are of this commit.

## The four scripts after the parts

| script | last line | exit | lines that are not right |
|---|---|---|---|
| `bash test/backend/plugin.sh` | `22 alike` | 0 | none |
| `bash test/backend/foreign.sh` | `16 alike` | 0 | none |
| `bash test/backend/certificates.sh` | the second of the lines below | 1 | the case `signedByWean`, as expected |
| `bash test/certificates/signature.sh` | `signed by wean, a change and another's key refused` | 0 | none |

All that `certificates.sh` said, for the index is not in git; its other 28 cases are right:

```
wrong: signedByWean
no signed index here: <tree>/data/certificates/certificates-Init-Std-Lean-Lake.All-Batteries-Plausible-Qq-Cli-LeanSearchClient-Aesop-ImportGraph-ProofWidgets-1-of-1.index
```

Each was run once, as it is, all four at the same time.

## The reproducers

### A function of C on Lean's objects

`lakefile.lean`:

```lean
import Lake
open System Lake DSL
package p
target l pkg : Dynlib := do
  let o ← buildO (pkg.buildDir / "f.o") (← inputTextFile (pkg.dir / "f.c")) #["-I", (← getLeanIncludeDir).toString] #["-fPIC"] "cc"
  buildSharedLib "l" (pkg.sharedLibDir / nameToSharedLib "l") #[o] #[] #["-L", (← getLeanLibDir).toString] (← getLeanLinkSharedFlags) "c++"
lean_exe m where moreLinkLibs := #[l]
```

`f.c`:

```c
#include <lean/lean.h>
lean_object *g(void) { return lean_mk_string("hi"); }
uint32_t f(uint32_t x) { return x + 1; }
```

`m.lean`:

```lean
@[extern "f"] opaque f : UInt32 → UInt32
@[extern "g"] opaque g : Unit → String
def main : IO Unit := do IO.println (f 1); IO.println (g ())
```

`lake exe m`. Lean: `2`, `hi`, exit 0. wean: `2`, then `nobody provides g, a function of C on objects of Lean, which wean has only for its own`, exit 1. Without `g` in `m.lean`, though still in `f.c`, both print `2` and exit with 0.

The script of `ffi` stops there. Its last command, run by hand, fails for a reason of its own, where Lean prints `7`, `"hi"` and exits with 0: `lake -d app build Test`, which precompiles the library and evaluates with it, ends with exit 1 and

```
error: Test.lean:1:0: error loading library, …/ffi/lib/.lake/build/lib/libleanffi.so: undefined symbol: lean_inc_heartbeat
```

This one is not cut down further.

### A shared library for a program of C

`lakefile.lean`:

```lean
import Lake
open Lake DSL
package p
@[default_target]
lean_lib R where
  defaultFacets := #[LeanLib.sharedFacet]
```

`R.lean`: `@[export f] def f (x : UInt32) : UInt32 := x + 1`

`main.c`:

```c
#include <stdint.h>
#include <stdio.h>
uint32_t f(uint32_t);
int main(void) { printf("%u\n", f(1)); }
```

`lake build`, then `P=$(lean --print-prefix)/lib/lean; cc -o a main.c .lake/build/lib/libp_R.so -L $P -lInit_shared -lleanshared_2 -lleanshared_1 -lleanshared -Wl,-rpath,$P -Wl,-rpath,$PWD && ./a`. Lean: `2`. wean's `lake build` ends with 0, but `libp_R.so` is a text that begins `wean: a module of Lean`, and the linker says `libp_R.so: file format not recognized; treating as linker script`, `syntax error`, exit 1.

### leanc on a file of C

`a.c`: `int main(void) { return 0; }`

`leanc -o a a.c`. Lean: exit 0. wean: `wean: no module of Lean among a.c, and wean has no part in C`, exit 1.

## Left out

As Lean's suite does not run them either: `tests/pkg/signal`, `tests/pkg/test_extern`, `tests/pkg/user_ext`, `tests/lake/tests/online`, `tests/lake/tests/toolchain`, `tests/lake/examples/bootstrap`.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 10 minutes for the part, after `package` on the same box, whose report has the setup; 4 minutes for the four scripts. Every step of `notes/cloud/compare.md` worked as written.
