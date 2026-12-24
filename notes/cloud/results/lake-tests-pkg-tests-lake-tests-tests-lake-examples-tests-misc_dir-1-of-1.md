# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 1 of 1

Commit ab1dcad, Linux x86_64, 111 of 111 files, 2026-12-24 03:35:13.

```
differs	lean/tests/lake/tests/precompileModules-importLake	exit 1: - Foo error: build failed Lake exited with code 1 
with-c	lean/tests/lake/examples/ffi	 
with-c	lean/tests/lake/examples/reverse-ffi	 
with-c	lean/tests/misc_dir/rc_sticky	wean: no module of Lean among rc_sticky.c, and wean has no part in C 
    101 alike
      1 differs
      6 left-out
      3 with-c
```

## The causes

| cause | folder | first command that failed |
|---|---|---|
| no `libLake_shared` of wean's on a box without `wasm.sh library` | `tests/lake/tests/precompileModules-importLake` | `lake -v build Foo` |
| a function of the package's C works on Lean's objects | `tests/lake/examples/ffi` | `lake exe -d lib standalone` |
| a shared library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |
| `leanc` takes no C | `tests/misc_dir/rc_sticky` | `leanc -o rc_sticky.produced rc_sticky.c` |

`WORST`: none. In all four folders wean fails where Lean succeeds. Under wean each ends with an error, none with a wrong answer. `alike` for a folder says only that its script ended with 0 under wean's lake; `tests/lake/tests/lock` skips itself.

### A precompiled module that imports Lake

It differs since `ab1dcad`; at `e4f0a3f` the folder was alike.

`lakefile.toml`:

```toml
name = "p"
precompileModules = true
defaultTargets = ["Foo"]
[[lean_lib]]
name = "Foo"
```

`Foo/ImportLake.lean`: `import Lake.Util.Casing`, `Foo.lean`: `import Foo.ImportLake`

`lake build`. Lean: exit 0. wean: exit 1 and

```
error: Foo.lean:1:0: error loading library, …/precompileModules_x2dimportLake_Foo_ImportLake.so: it was made with Lake.Util.Casing@8148612035202897048, which no library loaded before it has
```

Cause: `makeLoadedLake` in `scripts/wasm.sh` makes `libLake_shared` with wean's code only if `data/lean/library/whole` is there, and `notes/cloud/compare.md` never runs `wasm.sh library`. So `data/lean/wean/lib` is the installed Lean's, whose `libLake_shared.so` is C's and has none of wean's modules. Tried: a second home of the same programs, with a `libLake_shared.so` that `packPlugin Lake` made in 15 seconds, builds the folder with exit 0.

`test/backend/plugin.sh` meets the same: `UseLake.lean` is its only line that differs here. As written it does not start on Linux, as `cp -R <folder>/ <target>` in `test/backend/beside.sh` puts the folder itself into the target with GNU's `cp`; it was run from a copy with `<folder>/.`.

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

`nproc` 4, 16087 MB, `RUNNERS=3`; 9 minutes for the part, after `package` on the same box, whose report has the setup. Every step of `notes/cloud/compare.md` worked as written.
