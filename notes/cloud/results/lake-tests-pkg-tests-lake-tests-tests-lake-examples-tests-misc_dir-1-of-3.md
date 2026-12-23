# lake: tests/pkg tests/lake/tests tests/lake/examples tests/misc_dir, part 1 of 3

Commit 853ac9c, Linux x86_64, 37 of 37 files, 2026-12-23 15:45:55.

```
     35 alike
      2 left-out
```

## No cause left

No folder differs, so there is nothing to cut down. This job has no `WORST`.

`lake/tests/8448`, which stopped at `A:shared` in the run of 2758b99 because wean linked no C, is alike: `lake build` ends with `Build completed successfully (9 jobs).`, and `lake lean` of `B.lean`, `C.lean` and `D.lean` each says 2. `alike` for a folder says only that its script ended with 0 under wean's lake.

Left out, as Lean's suite does not run them either: `lake/tests/online`, `pkg/signal`.

## The box

4 processors, 16087 MB, `RUNNERS=3`; 15 minutes for the part, wean and lake made anew in it, and 18 for the setup and its checks. Every step of `notes/cloud/compare.md` worked as written.
