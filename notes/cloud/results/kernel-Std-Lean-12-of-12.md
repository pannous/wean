# kernel: Std Lean, part 12 of 12  

Commit decb8c0, Linux x86_64, 142 of 142 files, 2026-12-22 15:28:02.  

```
WORST: wean accepts, Lean does not: 0
alike: 357461 declarations, 142 files
```

No reproducers: no declaration differs.  

## The box  

`nproc` 4, memory 16087 MB; the part took 42 minutes with `RUNNERS` 3, all 142 files in one run from the start.  

- Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.  
- `refresh-seed.sh --fetch` prints a 404 of curl first, as there is no archive for Linux-x86_64, then builds the native wap here, as the note says. Every other step worked as written.  
