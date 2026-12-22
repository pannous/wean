# parser: tests/elab, part 2 of 4

Commit 5002cdc, Linux x86_64, 783 of 783 files, 2026-12-22 12:36:56.

```
WORST: wean reads another tree, or on where Lean stops: 1 files
        1  Command.end
           lean/tests/elab/1039.lean:24: @[local command_elab Lean.Parser.Command.end] def elabEnd' : CommandElab := fun stx =>
           Lean: (Lean.Parser.Command.end "end" (null `Something (null)))
           wean: (choice (_private._stdin.0.Something.MyNamespace.commandEnd_ "end" `Something) (Lean.Parser.Command.end "end" (null `Something (null))))
held up by an import that wean does not read whole: 99 files
       99  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/445.lean
alike: 683 of 783 files whole, 11487 of 13298 commands before the first difference
```
