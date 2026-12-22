# kernel: Std Lean, part 11 of 12

Commit e940a5f, Linux x86_64, 142 of 142 files, 2026-12-22 15:15:26.

```
WORST: wean accepts, Lean does not: 0
alike: 389063 declarations, 142 files
```

No reproducers: no declaration differs.  

## The box  

`nproc` 4, memory 16087 MB; the part took 125 minutes with `RUNNERS` 1, beside one or two others.  

- Parts 7 to 12 ran on this one box, three side by side with `RUNNERS` 1 each, not one after the other: with `RUNNERS` 3 a batch waited for its last large file, at a load of 1.3. Never more than three files at once, as `RUNNERS` 3 allows.  
- Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`. Its two checks ran side by side, after the oracle was built.  
- `refresh-seed.sh --fetch` prints a 404 of curl first, as there is no archive for Linux-x86_64, then builds the native wap here, as the note says. Every other step worked as written.  
