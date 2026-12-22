# parser: Std, part 1 of 2

Commit 7a680e4, Linux x86_64, 244 of 244 files, 2026-12-22 11:02:08.

```
WORST: wean reads another tree, or on where Lean stops: 1 files
        1  Command.in
           lean/src/Std/Data/Iterators/Lemmas/Consumers/Set.lean:23: open HashSet in
           Lean: (Lean.Parser.Command.in (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `HashSet))) "in" (Lean.Parser.Command.declaration (Lean.Parser.Co…
           wean: (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `HashSet)))
alike: 243 of 244 files whole, 18443 of 18448 commands before the first difference
```

## Reproducers  

One cause for all three files of both parts: `open <namespace> in`, where the namespace holds scoped syntax of an imported module that nothing has built before.  

```lean
open List in
def a := 1
```

- Lean: `(Lean.Parser.Command.in (Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `List))) "in" (Lean.Parser.Command.declaration …))`, `parsed 1 commands`  
- wean: `(Lean.Parser.Command.open "open" (Lean.Parser.Command.openSimple (null `List)))`, then `error 1:10: unexpected token 'in'; expected command`  

The same with `Lean`, `Lean.Order`, `Lean.Parser.Tactic`, `BitVec`, `Rat`, `Vector`, with `open scoped Lean in`, and with `Std.HashSet` after `import Std.Data.HashSet.Basic`. Whether the notation is used does not matter.  

The form in a term or a tactic breaks wean's run off, `wasm trap: out of bounds array access` in `place_text`; no file of Std shows it:  

```lean
def a := open Lean in 1
```

```lean
theorem a : True := by open Lean in trivial
```

Alike: a scoped notation the file declares itself, a namespace without scoped syntax of its own (`Nat`, `Classical`), `open Lean` without `in`, and `open Lean in` once a plain `open Lean` stands anywhere before it.  

### Where it comes from  

`in_tokens` (`parser/builtin.wap`) reads the text of a parser's definition with the same reader, in the middle of a command when `open … in` builds an imported parser. It gives the reader back `kept_start`, but neither `kept_stop` nor `kept`: the token kept for the place of `in` is then the last one of that definition.  

Tried on a copy of `parser/` outside of git, with `reader.kept_start = -1` for `reader.kept_start = saved_kept` as the only change: the three files of Std are alike to their ends, and so are 14 small files, among them all the forms above but `Std.HashSet`, which the file of Std stands for. The rest of Std was not read with it.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3. Both parts took 5 minutes, 2.5 of them for `import Std`; before them `import Init` took 3.3 minutes and the setup 2.5.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 1 of 1 files whole, 60 of 60 commands`.  

- Lean's answers for all 488 files were asked beforehand with `compare.sh --lean`, while wean read Init: the parts found them kept, so their minutes hold wean's time only.  
- `refresh-seed.sh --fetch` prints curl's 404 for a Linux archive first, as the note says. Every step worked as written.  
