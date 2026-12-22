# library: Init Std Lean lake/Lake, part 1 of 3

Commit 5eee666, Linux x86_64, 838 of 838 files, 2026-12-22 22:32:41.

```
differs	lean/src/Lean/Elab/App.lean	exit 0: olean.private ir ilean  
same-content	lean/src/Init/Data/SInt/Lemmas.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
same-content	lean/src/Init/Data/UInt/Basic.lean	bytes differ by what is shared or by the number of a macro's name: olean.private 
    835 alike
      1 differs
      2 same-content
```

## The causes

The nine modules in which a literal from `2 ^ 32` on was taken for a big number are alike now. Each of the 3 left was compiled again by wean and by the toolchain's `lean`, with the options of `test/backend/compare.sh`, and compared with the shipped files. No module failed to compile, stopped or was too slow.

| modules | cause | whose |
|---|---|---|
| 2 | a big number read from an import and one made in the file become one object, where Lean keeps two | wean, the content is the same |
| 1 | Lean's own binary does not give the shipped files either | not wean's |

### 1. Big numbers shared (2 modules, only `.olean.private`)

Lean's own binary gives the shipped files for both.

- `Init.Data.UInt.Basic`: 2055 objects in Lean, 2044 in wean. `18446744073709551616` is there 3 times in Lean and twice in wean; the 10 other objects missing stand on it.
- `Init.Data.SInt.Lemmas`: 98837 objects in Lean, 98957 in wean, so here wean has more. `9223372036854775808` is there 158 times in Lean and 157 in wean. But ten theorems, `Int64.minValue_le`, `Int64.neg_nonpos_iff`, `Int64.ofNat_mod` and `Int16.toInt64_ne_minValue` among them, have each their own copy of the term `(9223372036854775808 : Int64)`; in Lean all ten point to the one in `.olean`.

Both directions in small files:

```lean
theorem p (a : Int64) : Int64.minValue ≤ a := by simpa [Int64.le_iff_toInt_le] using a.minValue_le_toInt
```

- Lean: `.olean` of 13216 bytes
- wean: 13144 bytes

```lean
theorem p (a : Int64) : Int64.minValue ≤ a := by simpa [Int64.le_iff_toInt_le] using a.minValue_le_toInt
theorem q (a : Int64) : Int64.minValue ≤ a := by simpa [Int64.le_iff_toInt_le] using a.minValue_le_toInt
```

- Lean: 15472 bytes
- wean: 15848 bytes

A likely reading, not followed in a debugger: where a theorem holds the number twice, from two places, wean's sharing takes one for the other and makes the terms above it anew, so two theorems no longer point to the same term. Lean finds the two unequal and leaves the terms as they are. Why Lean finds them unequal, by `lean_sharecommon_eq` and the size of a number of a loaded file, was read in its source for the report of commit 1fe84f5.

### 2. Lean's own binary differs too (1 module)

`Lean.Elab.App`: `.olean.private`, `.ir`, `.ilean`. wean's six files are those of the toolchain's `lean`, byte for byte.

### Not seen in a module, but still different

The recursor's bound names:

```lean
inductive T : (Nat → Nat) → Prop
  | a : T (fun x => x) → T (fun z => z) → T id
#check @T.rec
```

- Lean: `… → motive (fun x => x) a → motive (fun z => z) a_1 → …`
- wean: `… → motive (fun x => x) a → motive (fun x => x) a_1 → …`

## The box

4 processors, 16087 MB, `RUNNERS=4`; 15 minutes for the part, its own building of `wean` included, and 12 for the setup and the checks. A few small files were compiled at low priority while it ran. Every step of the note worked as written.
