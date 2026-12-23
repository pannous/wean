# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 2 of 3

Commit 853ac9c, Linux x86_64, 37 of 37 files, 2026-12-23 15:42:29.

```
with-c	lean/tests/lake/examples/ffi	 
with-c	lean/tests/lake/examples/reverse-ffi	 
with-c	lean/tests/misc_dir/rc_sticky	wean: no module of Lean among rc_sticky.c, and wean has no part in C 
     34 alike
      3 with-c
```

## The causes

| cause | folders | first command that failed |
|---|---|---|
| the package's C uses functions of Lean's runtime | `tests/lake/examples/ffi` | `lake exe -d app app` |
| a library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |
| `leanc` takes no C | `tests/misc_dir/rc_sticky` | `leanc -o rc_sticky.produced rc_sticky.c` |

`WORST`: none. Lean's own commands pass all three folders on this box. All three end with an error, none gives a wrong answer silently. `alike` for a folder says only that its script ended with 0 under wean's lake. `tests/lake/tests/lock` is alike only because Lean's script skips itself.

### The package's C uses functions of Lean's runtime

`ffi` now builds (`lake -d app build -v` and `lake -d lib build -v` end with 0) and fails when the program starts:

```
Error: a library of C is not found: …/ffi/lib/.lake/build/lib/libleanffi.so: undefined symbol: lean_inc_heartbeat
```

Run by hand after that, `lake exe -d lib test` and `lake exe -d lib standalone` end with the same line, and `lake -d app build Test` with `error: Test.lean:1:0: error loading library, …`, the same symbol. The library is found: what it lacks is the symbol, so the words "is not found" mislead.

One function on Lean's objects is enough, even if nothing calls it. `lakefile.lean`:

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
def main : IO Unit := IO.println (f 1)
```

`lake exe m`. Lean: `2`, exit 0. wean builds `m:exe`, then exit 134: `Error: a library of C is not found: …/libl.so: undefined symbol: lean_mk_string`.

Two neighbours, both refused in clear words, where Lean prints `one` and ends with 0. `f.c` holds `lean_object *f(uint32_t x) { return lean_mk_string(x ? "one" : "none"); }`, `m.lean` has `opaque f : UInt32 → String` and prints `f 1`:

- as the shared library above, when it runs, exit 1: `nobody provides f, a function of C on objects of Lean, which wean has only for its own`
- as an `extern_lib` made by `buildStaticLib`, when it is linked, exit 1: `the package's own C, … libl.a …, could not be linked; it may call what the system has, but nothing of Lean's runtime`

### A library of wean's is no library for C's linker

`lib/lakefile.lean`:

```lean
import Lake
open Lake DSL
package r
@[default_target] lean_lib R where defaultFacets := #[LeanLib.sharedFacet]
```

`lib/R.lean`: `@[export r_f] def f (x : UInt32) : UInt32 := x + 1`. `main.c`:

```c
#include <stdint.h>
#include <stdio.h>
extern uint32_t r_f(uint32_t);
int main(void) { printf("%u\n", r_f(1)); }
```

`lake --dir=lib build` ends with 0 in both. Then `cc -o m main.c lib/.lake/build/lib/libr_R.so -L <prefix>/lib/lean -lInit_shared -lleanshared_2 -lleanshared_1 -lleanshared` and the rpaths of both folders. Lean: exit 0, `./m` prints `2`. wean, exit 1, as its library is a text:

```
/usr/bin/ld:lib/.lake/build/lib/libr_R.so: file format not recognized; treating as linker script
/usr/bin/ld:lib/.lake/build/lib/libr_R.so:1: syntax error
```

### `leanc` takes no C

`a.c`: `#include <lean/lean.h>` and `int main(void) { return 3; }`. `leanc -o a a.c`. Lean: exit 0, and `./a` ends with 3. wean, exit 1: `wean: no module of Lean among a.c, and wean has no part in C`.

## The box

`nproc` 4, 16 GB, `RUNNERS` 3, 13 minutes for the part, wean and lake made anew in it. Every step of `notes/cloud/compare.md` worked as written; the seed's 404 for a Linux archive came as foretold. Making wean the first time took 9 minutes, lake 4.
