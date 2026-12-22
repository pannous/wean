# Progress  

| 2026-12-22 | parse | elaborate | run alike |  
|---|---|---|---|  
| of Lean's `.lean` files | 5073 | 0 | 0 |  

- The copy has its own seed (`data/seed`), builds (`data/builds`) and job class: it takes a slot only while wap uses none.  
- The oracle judges any export file by Lean's own kernel (`test/kernel/oracle.sh`): `Init.Prelude`, 1824 declarations, all accepted.  
- **wean's kernel** (`wap kernel/main.wap <file.ndjson>`), its verdicts beside Lean's on 2026-12-22 (`test/kernel/compare.sh`):  
  - the kernel arena, 68 files, 406 declarations: all alike  
  - 703 mutated files, 11512 declarations: all alike but for 2 files that declare a name twice (Lean's reader stops there, wean refuses the declaration and reads on)  
  - 150 crafted inductive declarations: all alike  
  - `Init.Prelude` (1824) and `Init.SizeOf` (2517): all alike  
  - Lean's own modules, one declaration at a time in the cloud (`notes/cloud/results/kernel-*.md`): 3137441 declarations of 1694 files, all with Lean's verdict: `Init` whole, `Std` and `Lean` 7 of 12 parts whole, an eighth in part  
- Limits: numerals over 65536 bits and `Lean.reduceBool` give up; both are said aloud.  
- **wean's parser** (`wap parser/main.wap <file.lean>`), its syntax trees beside Lean's, command by command (`test/parser/compare.sh`):  
  - `Init`: 648 of 648 files whole, 39309 commands  
  - `Std`: 488 of 488 files whole, 34078 commands  
  - `Lean`: 1203 of 1217 files whole, 28343 of 28566 commands (parser of 5002cdc, `open … hiding` repaired since)  
  - `tests/elab`: the last of 4 parts 783 of 783 files whole, 12960 commands; the other three 2054 of 2350 before that repair  
- **Lean's own frontend as WebAssembly** (`bash scripts/wasm.sh wean`): Lean's parser, elaborator, tactics and interpreter, unchanged, compiled by wean's backend, on wean's runtime in Lean and its host in C. `data/lean/wean/bin/lean <args>` is called as `lean` is. Its output beside Lean's (`test/backend/compare.sh`):  
  - `tests/elab`, every 80th file: 39 of 39 alike  
  - `tests/compile` and `tests/compile_bench`, every 6th file: 15 alike, 1 needs sockets, 1 left out  
- Next: all of `tests/elab`, `elab_fail` and `compile` through that command in the cloud (jobs `read`), then its causes; processes, sockets and dynamic libraries on the host.  
