# parser: Lean, part 1 of 1

Commit 5002cdc, Linux x86_64, 1217 of 1217 files, 2026-12-22 12:45:09.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 1 files
        1  ambiguous parser name `macroArg
           lean/src/Lean/Elab/MacroArgUtil.lean:21:18: | `(macroArg| $id:ident:$stx) => pure (some id, (id : Term), stx)
held up by an import that wean does not read whole: 13 files
       13  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/src/Lean/Elab.lean
alike: 1203 of 1217 files whole, 28343 of 28566 commands before the first difference
```

## The smallest reproducers  

Every cause counted is one: `open … hiding` hides nothing from the name before `|` in a quotation. `open_declaration` in `parser/grammar.wap` opens the whole namespace for `openHiding` and drops the names after `hiding`; Lean keeps them (`OpenDecl.simple ns exs`, `resolveOpenDecls` in `Lean/ResolveName.lean`). The 13 files held up only import `Lean/Elab/MacroArgUtil.lean`, directly or through others; what stands in them after their imports was not compared.  

### wean stops: the hidden name counts beside the one that is meant  

```lean
import Lean.Parser.Term
namespace A
def p := Lean.Parser.Term.binderIdent
end A
namespace B
def p := Lean.Parser.Term.binderIdent
end B
open A hiding p
open B
#check `(p| x)
```

- Lean: `(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `p "|" `x ")"))`  
- wean: ``error 10:12: ambiguous parser name `p``  

### WORST, found by a probe and in no file of the part: a hidden parser is still read  

```lean
import Lean.Parser.Term
open Lean.Parser.Term hiding macroArg
#check `(macroArg| x)
```

- Lean: ``error 3:19: unknown parser `macroArg``  
- wean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" `x ")"))``, and reads on  

The same with a parser the file defines itself. `hole` in place of `macroArg` is alike, as it is a parser alias too, which Lean finds without the namespace.  

Alike in probes: `open … (name)` and `open … renaming a → b`. Of the findings of `parser-Lean-1-of-4.md`, the parser made by a function (`implicitBinder`) and the repeated `open` are alike now, the latter in under 3 s.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. About 22 minutes from the start of the setup to the end of the part; the part itself 15, of which `--warm Lean` took 3.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `test_compare.sh` ran beside `--warm Init`, and `compare.sh --lean` with 2 runners made Lean's answers during the warming and the first half of the part (846 s; all 1217 files answered). The reproducers were cut while the part ran.  
- `--warm Lean` ends with the error of `MacroArgUtil.lean` above, and the part goes on.  
