# parser: tests/elab, part 2 of 4

Commit 5002cdc, Linux x86_64, 783 of 783 files, 2026-12-22 12:36:56.

```
WORST: wean reads another tree, or on where Lean stops: 1 files
        1  Command.end
           lean/tests/elab/1039.lean:24: @[local command_elab Lean.Parser.Command.end] def elabEnd' : CommandElab := fun stx =>
           Lean: (Lean.Parser.Command.end "end" (null `Something (null)))
           wean: (choice (_private._stdin.0.Something.MyNamespace.commandEnd_ "end" `Something) (Lean.Parser.Command.end "end" (null `Something (null))))
held up by an import that wean does not read whole: 99 files
       99  the import Lean.Elab.MacroArgUtil is not read whole: lean/src/Lean/Elab/MacroArgUtil.lean:21:18: ambiguous parser name `macroArg
           lean/tests/elab/445.lean
alike: 683 of 783 files whole, 11487 of 13298 commands before the first difference
```

## Reproducers  

The part shows two causes.  

### Held up, 99 files: `open … hiding` hides nothing from the name of a parser  

```lean
import Lean.Parser.Syntax
open Lean.Parser.Term hiding macroArg
open Lean.Parser.Command
def a := `(macroArg| x:term)
```

- Lean: `parsed 3 commands`  
- wean: `error 4:21: ambiguous parser name `macroArg`  

`Lean/Elab/MacroArgUtil.lean` has these lines, so `import Lean` alone is refused, and with it every file that imports that module. Without `hiding macroArg` Lean and wean both stop, alike.  

`open_declaration` (`parser/grammar.wap`) opens the whole namespace for `openHiding` and drops the names after `hiding`; `parsers_declared` (`parser/builtin.wap`) then finds `macroArg` in `Term` and in `Command`. The results of Lean's own files were taken at 9aed38a; the refusal of ambiguous names is in 5002cdc, after it.  

Tried on a copy of `parser/` outside of git that passes over the hidden names (for the whole run, not for the scope of the `open`, so no fix to take over): `import Lean` is read whole, and all 99 files, `MacroArgUtil.lean` and the lines above are alike to their ends, 1902 of 1902 commands. The other 684 files were not read with it.  

### WORST, 1 file (`1039.lean`): an ambiguous `end` closes no scope  

```lean
import Lean.Elab.BuiltinCommand
namespace A
namespace B
local elab "end" x:ident : command => do
  Lean.Elab.Command.elabEnd (Lean.mkNode ``Lean.Parser.Command.end #[Lean.mkAtom "end", Lean.mkNullNode #[x, Lean.mkNullNode]])
end B
end A
```

- Lean, for `end A`: `(Lean.Parser.Command.end "end" (null `A (null)))`  
- wean, for `end A`: `(choice (_private._stdin.0.A.B.commandEnd_ "end" `A) (Lean.Parser.Command.end "end" (null `A (null))))`  

Both read `end B` as a `choice`. `elaborate_known` (`parser/grammar.wap`) follows only the first alternative of a `choice`, here the file's own `elab`, whose effect wean does not know: `B` stays open, and its local syntax with it.  

The same with `namespace`, where wean stops instead (`error 6:9: expected token`, Lean reads on):  

```lean
import Lean.Elab.BuiltinCommand
local elab "namespace" x:ident : command => do
  Lean.Elab.Command.elabNamespace (Lean.mkNode ``Lean.Parser.Command.namespace #[Lean.mkAtom "namespace", x])
namespace A
scoped notation "⟪" => 1
def a := ⟪
```

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 4. The part took 8 minutes, about 4 of them for `import Std` and `import Lean`; before it `import Init` took 2.3 and the setup about 2.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- Most of Lean's answers were asked beside the part with `compare.sh --lean` and `RUNNERS=2`, from the reading of the modules on.  
- `--warm` ends with status 0 though `import Lean` is not read whole, so `part.sh` goes on; only the line in `data/part.log` says it.  
- Every step worked as written.  
