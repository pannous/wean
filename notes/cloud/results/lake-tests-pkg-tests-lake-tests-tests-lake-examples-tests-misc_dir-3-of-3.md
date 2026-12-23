# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 3 of 3

Commit 853ac9c, Linux x86_64, 37 of 37 files, 2026-12-23 15:55:47.

```
     33 alike
      4 left-out
```

`WORST`: none. Nothing differs. `tests/lake/tests/externLib`, whose package has C of its own on numbers, is alike: its whole script ends with 0. `alike` for a folder says only that its script ended with 0 under wean's lake.

The four left out are those Lean's suite does not run: `tests/lake/examples/bootstrap`, `tests/lake/tests/toolchain`, `tests/pkg/test_extern`, `tests/pkg/user_ext`.

## The box

`nproc` 4, 16 GB, `RUNNERS` 3, 13 minutes for the part, wean and lake made anew in it; the setup and its checks served both parts of this box. Every step worked as written.
