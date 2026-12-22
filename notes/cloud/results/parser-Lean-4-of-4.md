# parser: Lean, part 4 of 4

Commit 9aed38a, Linux x86_64, 304 of 304 files, 2026-12-22 11:17:59.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 6 files
        4  unknown parser alias implicitBinderF
           lean/src/Lean/Elab/Deriving/BEq.lean:1:0: /-
        1  unknown parser alias matchAltTerm
           lean/src/Lean/Server/Rpc.lean:1:0: /-
        1  unknown parser alias importsM
           lean/src/Lean/Elab/DocString/Builtin.lean:1:0: /-
failed runs of wean: 1 files
        1  status 1: unknown parser alias importsM
           lean/src/Lean/Elab/DocString/Builtin/Scopes.lean:/-
alike: 297 of 304 files whole, 6259 of 6406 commands before the first difference
```

## The smallest reproducers  

### A parser named by a plain definition, used before `|` in a quotation  

```lean
import Lean.Parser.Term
def p := Lean.Parser.Term.binderIdent
#check `(p| x)
```

- Lean: `(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `p "|" `x ")"))`, `parsed 2 commands`  
- wean at 9aed38a: the run ends with status 1, `unknown parser alias p`  
- wean's parser of 0b2230b (with the fix 7b059c3): alike  

Every cause counted in the four parts is this one, under three names: `implicitBinderF` (`Lean/Elab/Deriving/Util.lean:17`), `importsM` (`Lean/Elab/DocString/Builtin/Scopes.lean:23`), `matchAltTerm` (`Lean/Server/Rpc/Deriving.lean:63`). The files counted as `refused` only import one of these three. The parts were not run again with the fix.  

A case of `WORST` that no file of the parts holds, a slow `open`, and the box: `parser-Lean-1-of-4.md`.  
