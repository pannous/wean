# parser: tests/elab, part 3 of 4

Commit 7f5aa43, Linux x86_64, 783 of 783 files, 2026-12-22 13:38:36.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 1 files
        1  the parser commandComment is a program: no expression: { fn := rawFn commandCommentBodyFn ( trailingWs := true ) }
           lean/tests/elab/frontend_meeting_2022_09_13.lean:56:0: @[command_parser] def commandComment := leading_parser "//-" >> commandCommentBody >> ppLine
alike: 782 of 783 files whole, 12908 of 12920 commands before the first difference
```

`WORST` is 0. One file stops, aloud and with the place, as `notes/parser.md` specifies for an added parser that is a program. The 12 commands from there to its end are not compared.  

## The smallest reproducer  

### A parser added by its attribute, made of a program (`frontend_meeting_2022_09_13.lean`)  

```lean
import Lean.Parser.Extension
open Lean Parser
def body : Parser := { fn := whitespace }
@[command_parser] def note := leading_parser "//-" >> body
```

- Lean: reads it whole, `parsed 3 commands`  
- wean: `error 4:0: the parser note is a program: no expression: { fn := whitespace }`  

The same with the structure written in place of `body`, and with `rawFn` around a function of the file, as the test has it. With that function, `def bodyFn (c : ParserContext) (s : ParserState) : ParserState := s.next c s.pos`, Lean reads a following `//- x` as `(note "//-" "x")`.  

## The reproducers of the report before this one  

Of its six, on commit 5002cdc, the small files of 1 to 5 are now alike: `open … hiding` (both files), a precedence in parentheses (`syntax:(10)`), `_root_` in the name of a `syntax`, `#guard_msgs in` before a `notation`, and `@[term_parser]`. Of the variants it names beside them none was run again. The sixth is the one above; it now stops at the definition and says why.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 4. 17 minutes from the start of the setup to the end, reproducers included; the part itself about 11, 7 of them for the imports `Std` and `Lean`.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`. Every step worked as written; `refresh-seed.sh --fetch` prints curl's 404 first, as the note says.  

- Beside the note, to save time: `test_compare.sh` ran beside `--warm Init`, and `compare.sh --lean` made Lean's answers for the 783 files while wean read the imports.  
