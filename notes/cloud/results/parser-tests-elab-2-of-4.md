# parser: tests/elab, part 2 of 4

Commit 7f5aa43, Linux x86_64, 783 of 783 files, 2026-12-22 13:39:34.

```
WORST: wean reads another tree, or on where Lean stops: 0 files
wean stops, Lean goes on: 1 files
        1  what the program for _private._stdin.0.Something.MyNamespace.commandEnd_ does to scopes and grammar is not known
           lean/tests/elab/1039.lean:16:0: end MyNamespace -- print "foo"
alike: 782 of 783 files whole, 13278 of 13298 commands before the first difference
```

## Reproducers  

The part shows one cause. `open … hiding`, which held up 99 files at 5002cdc, is alike now, and `1039.lean` no longer reads another tree but is refused.  

### wean stops, 1 file (`1039.lean`): an `end` that the file's own `elab` may read too  

```lean
import Lean.Elab.Command
local elab "end" x:ident : command => pure ()
end A
```

- Lean: `parsed 2 commands`, for `end A` `(choice (_private._stdin.0.commandEnd_ "end" `A) (Lean.Parser.Command.end "end" (null `A (null))))`  
- wean: the same tree for `end A`, then `error 3:0: what the program for _private._stdin.0.commandEnd_ does to scopes and grammar is not known`  

A refusal said aloud, as `elaborate_choice` (`parser/grammar.wap`) means it: the program is not run. The same with `local elab "namespace" x:ident : command`. The 20 commands of `1039.lean` after it were not compared by the part; with the first `local elab` and its use cut out (lines 1 to 7 and from 18 on) the rest of the file is alike.  

### Found beside the part, in none of its files: a replaced elaborator of a built-in command  

WORST: wean reads on where Lean stops.  

```lean
import Lean.Elab.Command
@[command_elab Lean.Parser.Command.open] def skip : Lean.Elab.Command.CommandElab := fun _ => pure ()
namespace A
scoped notation "⟪" => 1
end A
open A
def a := ⟪
```

- Lean: `error 7:9: expected token`, as `open A` opens nothing  
- wean: `parsed 6 commands`  

The other way round wean stops, with a wrong reason in place of a refusal:  

```lean
import Lean.Elab.Command
@[local command_elab Lean.Parser.Command.end] def keep : Lean.Elab.Command.CommandElab := fun _ => pure ()
section
local notation "⟪" => 1
end
def a := ⟪
```

- Lean: `parsed 5 commands`, as the section stays open  
- wean: `error 6:9: expected token`  

There is one reading only, no `choice`, so nothing asks whether the file has its own program for the command: wean takes the effect of Lean's own elaborator.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 4. 14 minutes with the setup: the check's `import Init` 3, the part 11, of them `import Std` 2 and `import Lean` 6.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`. Lean's answers were asked beside the reading of the modules with `compare.sh --lean` and `RUNNERS=2`. Every step worked as written.  
