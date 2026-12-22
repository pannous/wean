# parser: Init, part 2 of 2  

Commit 7a680e4, Linux x86_64, 324 of 324 files, 2026-12-22 10:56:18.  

```
WORST: wean reads another tree, or on where Lean stops: 4 files
        4  Command.in
           lean/src/Init/Data/UInt/Bitwise.lean:23: open Lean in
           Lean: (Lean.Parser.Command.in (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean))) "in" (Lean.Parser.Command.in (Lean.Parser.Command.set_op…
           wean: (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean)))
alike: 320 of 324 files whole, 16453 of 19250 commands before the first difference
```

## The reproducer  

The cause `Command.in` is the only one, and one reproducer stands for all its files (4 files here, Init/Data/String/Basic.lean, Init/Data/UInt/Bitwise.lean, Init/Data/UInt/Lemmas.lean, Init/Data/Vector/Basic.lean). The file:  

```lean
prelude
import Init.Notation
open Lean in
def a := Type
```

- Lean: `(Lean.Parser.Command.in (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean))) "in" (Lean.Parser.Command.declaration …))`, `parsed 1 commands`  
- wean: `(Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `Lean)))`, then `error 3:10: unexpected token 'in'; expected command`  

So wean does not take the `in` and then refuses the file loudly; it counts as `WORST` because the `open` stands alone as another tree. What follows in these files was not compared.  

What was tried around it, each alike or not by `compare.sh`:  

- not alike: `open Int in` after `import Init.Data.Int.Basic`; `open List in` and `open Lean in` with all of Init imported, the latter before `def`, `theorem`, `macro`, `macro_rules`, `#check`, also in a section or namespace, also inside `set_option … in`  
- alike: `open Lean in` after `import Init.Prelude` only; `open Nat in`, `open Lean (Syntax) in`; `open Lean in` where `open Lean` stands before it; `open N in` where the file itself declares the scoped notation of `N`  

This fits a namespace whose scoped syntax comes from an import and becomes active only by this `open` (`activate` within `run_opened`, `parser/grammar.wap`). That is a reading of the cases above, not traced in wean.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3; the part took 1.6 minutes, both parts with the setup about 10.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`. `--warm Init` took 152 seconds.  

- `cloud-toolchain.sh` was run without `sudo`, as the box is root already.  
- `refresh-seed.sh --fetch` prints the 404 of curl the note foretells and builds the native wap here.  
- Beside the warming, Lean's answers for all files of Init were made ahead by `compare.sh --lean`, so the minutes of the part hold no time of Lean's.  
