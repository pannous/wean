# parser: tests/elab, part 1 of 4

Commit 5002cdc, Linux x86_64, 784 of 784 files, 2026-12-22 12:38:52.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
held up by an import that wean does not read whole: 104 files
      104  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/569.lean
alike: 680 of 784 files whole, 10404 of 12118 commands before the first difference
```

The 104 files are held up at their imports, so what else wean may differ in there is not known. All other 680 are whole: no other cause was found.  

## The smallest reproducers  

`open N hiding x` opens `x` all the same. `open_declaration` in `parser/grammar.wap` hands `openHiding` to `open_names` with the namespace only; the hidden names (child 2) are not read. It has two effects.  

### The one cause of this part: a name counted as ambiguous  

```lean
import Lean.Parser.Syntax
open Lean.Parser.Term hiding macroArg
open Lean.Parser.Command
#check `(macroArg| $x)
```

- Lean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" (Lean.Parser.Command.macroArg.antiquot "$" (null) `x (null)) ")"))``, `parsed 3 commands`  
- wean: ``error 4:19: ambiguous parser name `macroArg``  

This is `Lean/Elab/MacroArgUtil.lean:21`. Without the `hiding` both parsers call the name ambiguous, and are alike. The check for ambiguous names came with 5002cdc.  

### WORST, found by a probe and in no file of this part: wean reads by the hidden parser  

```lean
import Lean.Parser.Term
open Lean.Parser.Term hiding macroArg
#check `(macroArg| $x)
```

- Lean: ``error 3:19: unknown parser `macroArg``  
- wean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" (term.pseudo.antiquot "$" (null) `x (null)) ")"))``, `parsed 2 commands`  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. About 17 minutes from the setup to the end, reproducers included; the part itself about 6, as the modules were read and Lean's answers made before.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `test_compare.sh` ran beside `--warm Init` (149 s), and before the part `compare.sh --warm` (Std 121 s, Lean 106 s) ran beside `compare.sh --lean` on the part's files.  
- `--warm Lean` ends with the error above, so the modules of Lean that import `MacroArgUtil` were not read.  
