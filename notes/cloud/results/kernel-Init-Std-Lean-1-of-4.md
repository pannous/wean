# kernel: Init Std Lean, part 1 of 4

Commit e6d1fb7, Linux x86_64, 589 of 589 files, 2026-12-23 20:25:56.

```
WORST: wean accepts, Lean does not: 0
alike: 1151971 declarations, 589 files
```

No reproducers: no declaration differs. The 589 rows are 589 different files, none with a count of 0.

## The box

`nproc` 4, memory 16087 MB, `RUNNERS` 3; the part took 7 minutes, the first of two on this box (parts 1 and 2), the setup and the checks 8 minutes.

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.

- The commit in the head of this file is not that of the kernel that ran: `test/part.sh` names the last commit of `kernel/` (e6d1fb7), but runs `wean/Kernel` (`WEAN_KERNEL=$tree/wean`), whose last commit is 475a61d. `source` there is `wean` only for the backend's jobs. So kept rows are also not dropped when only `wean/Kernel` changes.
- The oracle and the exporter were built before `test_compare.sh` and the comparison of `Init.Data.List.Basic` ran side by side, and `scripts/wasm.sh kernel` beside them; that build is the longest step of the checks, 5 minutes.
- The 404 of `refresh-seed.sh --fetch` for a Linux archive came as the note says. All other steps worked as written.
