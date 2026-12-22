# parser: tests/elab, part 4 of 4

Commit 7f5aa43, Linux x86_64, 783 of 783 files, 2026-12-22 13:35:10.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
alike: 783 of 783 files whole, 12960 of 12960 commands before the first difference
```

## Reproducers  

None: no file differs. The two reproducers of this part at 5002cdc, both of `open … hiding`, were compared again and are alike to their ends: ``#check `(macroArg| x:term)`` with `macroArg` hidden in one of two opened namespaces, and ``#check `(macroArg| x)`` with it hidden in the only one. `Lean/Elab/MacroArgUtil.lean` is read whole, so the 103 files it held up are compared to their ends.  

Of the repo's own probes `hiding.lean` and `rooted.lean` are alike. `program.lean` is refused aloud, as `notes/parser.md` has it for a program that is not known; no file of the part shows this:  

```lean
import Lean.Elab.Command
namespace Something
local elab "end" id:ident : command => return
end Something
end Something
```

- Lean: reads on after line 4  
- wean: `error 4:0: what the program for _private._stdin.0.Something.commandEnd_ does to scopes and grammar is not known`  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3, about 13 minutes from the setup to the end of the part, 8 of them the part, 4 of those the reading of the modules.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- The box has no `zstd`, so Lean came by the zip. `refresh-seed.sh --fetch` prints a 404 of curl first and builds the native wap here, as the note says.  
- Beside the note, to save time: `compare.sh --lean` made Lean's answers for the part's files while Init was read, and two further `--warm` runs (`Lean.Meta.Tactic.Grind` and `Lean.Server`; `Lean.Compiler.LCNF`, `Lean.Elab.Tactic.Do`, `Lean.Elab.Tactic.Omega` and `Lean.Meta.Tactic.Simp`) ran beside the part's own. A run of the parser takes up to 4.2 GB while it reads modules, so three fit in 16 GB.  
