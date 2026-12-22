# parser: tests/elab, part 1 of 4

Commit 5002cdc, Linux x86_64, 240 of 784 files, 2026-12-22 12:35:07.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
held up by an import that wean does not read whole: 31 files
       31  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/569.lean
alike: 209 of 240 files whole, 3497 of 4048 commands before the first difference
```
