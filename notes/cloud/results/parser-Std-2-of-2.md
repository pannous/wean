# parser: Std, part 2 of 2

Commit 7a680e4, Linux x86_64, 244 of 244 files, 2026-12-22 11:03:13.

```
WORST: wean reads another tree, or on where Lean stops: 2 files
        2  Command.in
           lean/src/Std/Internal/Do/Triple/Basic.lean:42: open Lean in
           Lean: (Lean.Parser.Command.in (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean))) "in" (Lean.Parser.Command.declaration (Lean.Parser.Comma…
           wean: (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean)))
alike: 242 of 244 files whole, 15566 of 15630 commands before the first difference
```

## Reproducers  

Both files have the cause of part 1, `open <namespace> in` with scoped syntax of an imported module: the reproducers, where it comes from and the box are in [parser-Std-1-of-2.md](parser-Std-1-of-2.md).  

- `Std/Internal/Do/Triple/Basic.lean:42`: `open Lean in`  
- `Std/Data/String/ToNat.lean:98`: `open Std.Do in`  
