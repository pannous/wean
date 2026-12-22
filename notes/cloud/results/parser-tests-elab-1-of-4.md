# parser: tests/elab, part 1 of 4

Commit 7f5aa43, Linux x86_64, 784 of 784 files, 2026-12-22 13:38:21.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 1 files
        1  Lake.Toml.true: lit is not known to the grammar
           lean/tests/elab/newdo.lean:1:0: import Lean
alike: 783 of 784 files whole, 12068 of 12118 commands before the first difference
```

One file is not whole. It is held up at its second line, `import Lake`; a copy without that line is alike in all its 51 commands, so nothing else in it differs.  

## The smallest reproducers  

### The one cause of this part: a parser made by a function whose body is a program  

`Lake.Toml.lit` is `def lit (kind) (p : ParserFn) … : Parser where fn := litFn …`: no combinator, but a program. wean reads its module without complaint and refuses, aloud, when a parser that stands on it is used. The same without Lake:  

```lean
import Lean
open Lean Parser
def word (k : SyntaxNodeKind) : Parser where
  fn := nodeFn k (rawFn (takeWhile1Fn Char.isAlpha "word"))
def yes : Parser := word `yes
#check `(yes| yes)
```

- Lean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `yes "|" (yes "yes") ")"))``, `parsed 4 commands`  
- wean: `yes: word is not known to the grammar`, status 1  

As the file has it, by the parsers of Lake's TOML:  

```lean
import Lake.Toml.Grammar
#check `(Lake.Toml.boolean| true)
```

- Lean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `Lake.Toml.boolean "|" (Lake.Toml.boolean (Lake.Toml.true "true")) ")"))``, `parsed 1 commands`  
- wean: `Lake.Toml.true: lit is not known to the grammar`, status 1  

`import Lake` meets this in `Lake/Toml/Elab/Value.lean`, which matches on `` `(boolean|true) ``. `import Lake.Toml.Grammar` alone is alike.  

### The next cause behind it, in no file of this part  

```lean
import Lake.Toml.Grammar
open Lake.Toml
#check `(val| $x)
```

- Lean: ``(Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `val "|" (Lake.Toml.val.pseudo.antiquot "$" (null) `x (null)) ")"))``, `parsed 2 commands`  
- wean: `Lake.Toml.recNodeWithAntiquot: withCache is not known to the grammar`, status 1  

In these three wean gives no place: the message has no `error <line>:<column>`, so the comparison counts it as a failed run. Through an import it is a refusal with its place.  

### `open … hiding`  

Both reproducers of this part at 5002cdc (a name counted as ambiguous, and the WORST by the hidden parser) are alike at 7f5aa43.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. The part with its preparation took 691 s: Lean's answers 192 s beside the reading of Std (115 s) and Lean (301 s), then `part.sh` 275 s. The reading of Init before it took 148 s.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `test_compare.sh` ran beside `--warm Init`, and before the part `compare.sh --warm Std Lean` ran beside `compare.sh --lean` on the part's files.  
