# library: Init Std Lean lake/Lake, part 1 of 3

Commit 475a61d, Linux x86_64, 838 of 838 files, 2026-12-23 21:05:27.

```
differs	lean/src/Lean/Elab/App.lean	exit 0: olean.private ir ilean  
same-content	lean/src/Init/Data/SInt/Lemmas.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
same-content	lean/src/Init/Data/UInt/Basic.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    835 alike
      1 differs
      2 same-content
```

## The causes

The same 3 modules as in the run of commit a853803. Each was compiled again here by wean and by the toolchain's `lean`, with the options of `test/backend/compare.sh`, and compared with the shipped files. No module failed to compile, stopped or was too slow.

| modules | cause | whose |
|---|---|---|
| 2 | equal big numbers become one object in wean where Lean keeps two | wean, the content is the same |
| 1 | Lean's own binary does not give the shipped files either | not wean's |

### 1. Big numbers shared (2 modules, only `.olean.private`)

Lean's own binary gives the shipped files for both.

- `Init.Data.UInt.Basic`: 2055 objects in Lean, 2044 in wean; `18446744073709551616` is there 3 times in Lean, twice in wean. The first object that differs is number 246 (from 0), at byte 9864: a big number in Lean, an application in wean.
- `Init.Data.SInt.Lemmas`: 98837 objects in Lean, 98957 in wean; `9223372036854775808` is there 158 times in Lean, 157 in wean. The first object that differs is number 13697, at byte 464864: an application in both, of other objects.

Both directions in small files, by the size of the `.olean`:

```lean
theorem p (a : Int64) : Int64.minValue ≤ a := by simpa [Int64.le_iff_toInt_le] using a.minValue_le_toInt
```

- Lean: 13216 bytes, 387 objects, `9223372036854775808` twice
- wean: 13144 bytes, 384 objects, the number once

With the same theorem a second time, as `q`:

- Lean: 15472 bytes, 459 objects, the number 3 times
- wean: 15848 bytes, 470 objects, the number twice

### 2. Lean's own binary differs too (1 module)

`Lean.Elab.App`: `.olean.private`, `.ir`, `.ilean`. wean's six files are those of the toolchain's `lean`, byte for byte.

## The box

4 processors, 16087 MB, `RUNNERS=3`; 18 minutes for the part, with `scripts/wasm.sh wean` made once more, on the box that did `read` 1 of 3 before, whose setup and checks served for both. Every step of the note worked as written.
