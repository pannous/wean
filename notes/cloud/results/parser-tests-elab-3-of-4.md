# parser: tests/elab, part 3 of 4

Commit 5002cdc, Linux x86_64, 783 of 783 files, 2026-12-22 12:37:16.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 1 files
        1  unexpected token '=>'; expected ')'
           lean/tests/elab/precDSL.lean:6:23: | `(function $x:ident => $b) => `(fun $x:ident => $b)
held up by an import that wean does not read whole: 91 files
       91  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/529.lean
alike: 691 of 783 files whole, 10636 of 12920 commands before the first difference
```

`WORST` is 0 in the files of this part, but the probes below give other trees from the same causes: 1, 2, 4 and 5 are each a `WORST` in a small file.  

## The smallest reproducers  

The part has two causes. The first holds up 91 files, every one that imports all of `Lean`; four more stand behind it (3 to 6).  

### 1. `open … hiding` hides nothing (91 files)  

```lean
import Lean.Parser.Syntax
open Lean.Parser.Term hiding macroArg
open Lean.Parser.Command
#check `(macroArg| x:term)
```

- Lean: reads it whole, `parsed 3 commands`  
- wean: `error 4:19: ambiguous parser name `macroArg`  

WORST, with `Lean.Parser.Term` opened alone:  

```lean
import Lean.Parser.Syntax
open Lean.Parser.Term hiding macroArg
#check `(macroArg| x)
```

- Lean: `error 3:19: unknown parser `macroArg`  
- wean: `` (Lean.Parser.Command.check "#check" (Lean.Parser.Term.dynamicQuot "`(" `macroArg "|" `x ")")) ``, and reads on  

`open_declaration` in `parser/grammar.wap` opens the namespace for `openHiding` and drops the names after it. Since 5002cdc two parsers of one name are ambiguous, so this stops `Lean/Elab/MacroArgUtil.lean:21`.  

### 2. A precedence or priority in parentheses drops the rule (`precDSL.lean`)  

WORST:  

```lean
syntax:(10) "foo " term : term
#check foo x
```

- Lean: `(Lean.Parser.Command.check "#check" (termFoo_ "foo" `x))`  
- wean: `(Lean.Parser.Command.check "#check" (Lean.Parser.Term.app `foo (null `x)))`; only stderr says `adds nothing: no rule rewrites («prec(_)» …)`  

The same with `notation:(10+1)`, `macro:(10+1)`, `elab:(10+1)`, `term:(10+1)` as an item and `syntax (priority := (5+1))`; `infix:(60+5)` stops at its first use. `syntax:lead` and `syntax:max` are alike. Lean's rule is `macro "(" p:prec ")" : prec => return p` in `Init/Notation.lean`, and its twin for `prio`.  

## Behind the first cause  

The 91 files were read once more by a copy of `parser/` outside of git in which `hiding` hides its names: all of `Lean` is then read whole, and 87 of the 91 files are alike, 2331 of 2363 commands. This is not in the counts above. The other four, their small files read by the parser as committed:  

### 3. `_root_` in the name of a `syntax` or `macro` (`1374.lean`)  

```lean
namespace A
syntax (name := _root_.B.foo) "foo " term : term
end A
#check foo x
```

- Lean: the kind `A._root_.B.foo`  
- wean: the kind `B.foo`  

Lean's `register_simp_attr` is made so. In `1374.lean` wean also says on stderr that `registerSimpAttr` adds nothing, `unknown parser declaration/category/alias `Parser.Tactic.simpPre``; whether an attribute registered so is then read was not told apart.  

### 4. `#guard_msgs … in` before a command that adds to the grammar (`missingDocsTacticAlt.lean`)  

WORST:  

```lean
#guard_msgs in
notation "foo " x => x
#check foo x
```

- Lean: `(Lean.Parser.Command.check "#check" (termFoo_ "foo" `x))`  
- wean: `(Lean.Parser.Command.check "#check" (Lean.Parser.Term.app `foo (null `x)))`  

The same with `syntax` and with `(drop error)`. `set_option … in` is alike.  

### 5. A parser added by its attribute (`termParserAttr.lean`)  

WORST:  

```lean
import Lean.Parser.Term
@[term_parser] def tst := leading_parser "foo " >> Lean.Parser.termParser
#check foo 1
```

- Lean: `(Lean.Parser.Command.check "#check" (tst "foo" (num "1")))`  
- wean: `(Lean.Parser.Command.check "#check" (Lean.Parser.Term.app `foo (null (num "1"))))`  

### 6. The same for a command, with a parser that is a program (`frontend_meeting_2022_09_13.lean`)  

```lean
import Lean.Parser.Extension
open Lean Parser
def bodyFn (c : ParserContext) (s : ParserState) : ParserState := s.next c s.pos
def body : Parser := { fn := rawFn bodyFn (trailingWs := true) }
@[command_parser] def note := leading_parser "//-" >> body
//- x
```

- Lean: reads the last line as a command  
- wean: `error 6:0: unexpected token '//'; expected command`; that the definition is not taken up is not said  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. 16 minutes from the checks of section 2 to the end, reproducers and the second reading included; the part itself about 8, 3 of them for the imports `Std` and `Lean`.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`. Every step worked as written; `refresh-seed.sh --fetch` prints curl's 404 first, as the note says.  

- Beside the note, to save time: `compare.sh --lean` made Lean's answers for the 783 files while wean read the imports, and the copy of the parser read its own imports while the part ran.  
