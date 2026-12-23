# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 2 of 3

Commit 2758b99, Linux x86_64, 37 of 37 files, 2026-12-23 12:15:16.

```
with-c	lean/tests/lake/examples/ffi	wean: /home/user/wean/data/lean/programs/suite/tests/lake/examples/ffi/lib/.lake/build/lib/libleanffi.a is no module of Lean, and wean has no part in C 
with-c	lean/tests/lake/examples/reverse-ffi	 
with-c	lean/tests/misc_dir/rc_sticky	wean: rc_sticky.c is no module of Lean, and wean has no part in C 
     34 alike
      3 with-c
```

## The causes

| cause | folders | first command that failed |
|---|---|---|
| no C can be linked | `tests/lake/examples/ffi` | `lake -d app build -v` |
| a library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |
| `leanc` takes no C | `tests/misc_dir/rc_sticky` | `leanc -o rc_sticky.produced rc_sticky.c` |

`WORST`: none. All three are refused with an error, none gives a wrong answer silently. Lean's own commands pass all three folders on this box. `tests/pkg/def_clash` and `tests/pkg/leanchecker` are alike.

`tests/lake/tests/lock` is alike only because Lean's script skips itself.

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

`lake exe m`. Lean: `2`, exit 0. wean, exit 1: `wean: …/libf.a is no module of Lean, and wean has no part in C`.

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

`lake --dir=lib build` ends with `Built R:shared` in both. Then `cc -o m main.c lib/.lake/build/lib/libr_R.so -L <prefix>/lib/lean -lInit_shared -lleanshared_2 -lleanshared_1 -lleanshared` and the rpaths of both folders. Lean: exit 0, `./m` prints `2`. wean, exit 1, as its library is a text:

```
/usr/bin/ld:lib/.lake/build/lib/libr_R.so: file format not recognized; treating as linker script
/usr/bin/ld:lib/.lake/build/lib/libr_R.so:1: syntax error
```

### `leanc` takes no C

`a.c`: `#include <lean/lean.h>` and `int main(void) { return 3; }`. `leanc -o a a.c`. Lean: exit 0, and `./a` ends with 3. wean, exit 1: `wean: a.c is no module of Lean, and wean has no part in C`.

## The box

4 cores, 16 GB, 13 minutes with 4 runners, of which part builds wean and lake again. Every step of `notes/cloud/compare.md` worked as written; the seed's 404 for a Linux archive came as foretold.
