# parser: Lean, part 1 of 4

Commit 9aed38a, Linux x86_64, 305 of 305 files, 2026-12-22 11:13:45.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 4 files
        3  unknown parser alias implicitBinderF
           lean/src/Lean/Elab.lean:1:0: /-
        1  unknown parser alias importsM
           lean/src/Lean/Elab/DocString/Builtin/Keywords.lean:1:0: /-
alike: 301 of 305 files whole, 7057 of 7109 commands before the first difference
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

### WORST, found by a probe and in no file of the parts: a function that makes a parser is taken for a parser  

```lean
import Lean.Parser.Term
#check `(Lean.Parser.Term.implicitBinder| {x})
```

- Lean: ``error 2:42: unknown parser `Lean.Parser.Term.implicitBinder``  
- wean, at 9aed38a and at 0b2230b: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `Lean.Parser.Term.implicitBinder "|" (Lean.Parser.Term.implicitBinder "{" …``, `parsed 1 commands`  

The same with `` `(Lean.Parser.Term.matchAlt| | x => x) ``: Lean stops at 2:36, wean reads on. Both definitions have a parameter with a default (`requireType := false`, `rhsParser := termParser`), so probably Lean takes them for functions and not for parsers; `instBinder`, which has none, is alike.  

### Slow, though alike: the same `open` again inside a namespace  

`Lean/Meta/Tactic/TryThis.lean` (part 1) is alike but takes 2 min 49 s, so with the 60 s `compare.sh` has by default it would count as failed. Its second `open` (line 339) starts it. Without imports:  

```lean
namespace Nat
open Nat List Array Option String
open Nat List Array Option String
open Nat List Array Option String
```

- Lean: `parsed 4 commands` in 0.3 s  
- wean: not done after 25 s; with two of the `open` lines 0.7 s  

`open_names` in `parser/grammar.wap` opens every space `namespaces_of` gives, whether it exists or not, and each of them multiplies what the next name may mean. The comment over `namespaces_of` says one that does not exist opens nothing. The code is the same at 0b2230b.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. All four parts one after the other on this box: about 25 minutes from the start of the checks of section 2 to the end, reproducers included; the parts themselves about 9, as Lean's answers were made before.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: before part 1 the modules were read by `compare.sh --warm Std` and `--warm Lean` (90 s and 437 s, Init 122 s) while `compare.sh --lean` made Lean's answers.  
- `--warm Lean` ends with `error 1:0: unknown parser alias implicitBinderF` and leaves 147 modules unread; while the parts ran, a second `--warm` was given the unread ones by name.  
