# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 1 of 1

Commit 0e930f8, Linux x86_64, 111 of 111 files, 2026-12-23 22:48:46.

```
with-c	lean/tests/lake/examples/ffi	 
with-c	lean/tests/lake/examples/reverse-ffi	 
with-c	lean/tests/misc_dir/rc_sticky	wean: no module of Lean among rc_sticky.c, and wean has no part in C 
    102 alike
      6 left-out
      3 with-c
```

## The causes

The counts are those of the three parts of 853ac9c: 102 alike, 3 with C, 6 left out, and the same folders. No `WORST`, none that differs. No program that imports Lean ends otherwise; which ones there are, and the time and size of making one, stands in the results of `package` of this run. `alike` for a folder says only that its script ended with 0 under wean's lake. Lean's own commands pass the three folders with C on this box.

| cause | folder | first command that failed |
|---|---|---|
| a function of the package's C works on Lean's objects | `tests/lake/examples/ffi` | `lake exe -d lib standalone` |
| a library of wean's is no library for C's linker | `tests/lake/examples/reverse-ffi` | `make run`, there `cc -o out/main main.c … -lrffi_RFFI` |
| `leanc` takes no C | `tests/misc_dir/rc_sticky` | `leanc -o rc_sticky.produced rc_sticky.c` |

### A function of the package's C works on Lean's objects

This folder comes further than with 853ac9c, where the first `lake exe` ended with an undefined symbol. Now `lake exe -d app app` and `lake exe -d lib test` give 3. Then `lake exe -d lib standalone`:

- wean: `3`, `nobody provides myLeanFun, a function of C on objects of Lean, which wean has only for its own`
- Lean goes on to the end of the script; its last lines are `info: Test.lean:3:0: 7`, `info: Test.lean:4:0: "hi"`, `Build completed successfully (19 jobs).`

### A library of wean's is no library for C's linker

- wean: `/usr/bin/ld:lib/.lake/build/lib/librffi_RFFI.so: file format not recognized; treating as linker script`, `librffi_RFFI.so:1: syntax error`, `make: *** [Makefile:28: out/main] Error 1`
- Lean: `out/main-local`, `output: 6`, exit 0

### `leanc` takes no C

- wean: `wean: no module of Lean among rc_sticky.c, and wean has no part in C`
- Lean: `./rc_sticky.produced` runs, exit 0

The smallest packages for these three are in the results of part 2 of 3 of 853ac9c; they were not run again here.

The 6 left out are those that Lean's suite does not run either: `tests/pkg/signal`, `test_extern`, `user_ext`, and `tests/lake`'s `online`, `toolchain`, `bootstrap`.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`, 14 minutes for the part, wean and lake made anew in it; the setup and its checks served both parts of this box, and 475a61d was built beside it. The network refused `reservoir.lean-lang.org` and `example.com`. Every step of the note worked as written.
