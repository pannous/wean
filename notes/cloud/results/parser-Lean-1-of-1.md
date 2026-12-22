# parser: Lean, part 1 of 1  

Commit 7f5aa43, Linux x86_64, 1217 of 1217 files, 2026-12-22 13:41:41.  

```
WORST: wean reads another tree, or on where Lean stops: 0 files
alike: 1217 of 1217 files whole, 28566 of 28566 commands before the first difference
```

## The smallest reproducers  

None: no file differs, not even in form, and Lean answered all 1217.  

Both reproducers for `open … hiding` that this file gave at commit 5002cdc are alike now: the hidden name beside the one that is meant (`(p| x)` after `open A hiding p`, `open B`), and the hidden parser that was still read (`(macroArg| x)` after `open Lean.Parser.Term hiding macroArg`), which wean refuses where Lean does.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. About 19 minutes from the boot of the box to the end of the part; the part itself 14, of which `--warm Lean` took 7 (432 s, beside two runs of Lean).  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `test_compare.sh` ran beside `--warm Init`, and `compare.sh --lean` with 2 runners made Lean's answers during the warming and the start of the part.  
