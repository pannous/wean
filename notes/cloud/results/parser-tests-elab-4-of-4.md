# parser: tests/elab, part 4 of 4

Commit 5002cdc, Linux x86_64, 783 of 783 files, 2026-12-22 12:35:52.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
held up by an import that wean does not read whole: 103 files
      103  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/677.lean
alike: 680 of 783 files whole, 11049 of 12960 commands before the first difference
```

## The smallest reproducers  

One cause holds up all 103 files, and a probe of it finds a case of `WORST`. The checkout is 059753e, its parser that of 5002cdc.  

### `open … hiding` opens the hidden names too: a parser's name becomes ambiguous  

```lean
import Lean.Parser.Syntax
open Lean.Parser.Term hiding macroArg
open Lean.Parser.Command
#check `(macroArg| x:term)
```

- Lean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" (Lean.Parser.Command.macroArg …``, `parsed 3 commands`  
- wean: ``error 4:19: ambiguous parser name `macroArg``  

`Lean/Elab/MacroArgUtil.lean` is written so (lines 14 and 21). It is the only module kept with a fault, but `Lean` imports it, so no file that sees it is read past its imports: 1911 of the part's 12960 commands were therefore not compared, and what else may differ in them is not known.  

### WORST, found by a probe and in no file of the part: a hidden name is still read as a parser  

```lean
import Lean.Parser.Command
open Lean.Parser.Term hiding macroArg
#check `(macroArg| x)
```

- Lean: ``error 3:19: unknown parser `macroArg``  
- wean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" `x ")"))``, `parsed 2 commands`  

Both come from `open_declaration` in `parser/grammar.wap` (line 136): for `openHiding` it opens the whole namespace and never looks at the names after `hiding`. `open Lean.Parser.Term (macroArg)` is alike.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3, about 12 minutes from the setup to the end of the part, 6 of them the part.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `compare.sh --lean` made Lean's answers for the part's files while the modules were read, and a second `--warm` (`Lean.Meta.Tactic.Grind`, `Lean.Meta.Tactic.Simp`, `Lean.Compiler.LCNF`, `Lean.Server`) ran beside the part's own.  
- `--warm Lean` ends with the error above.  
