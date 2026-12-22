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
  - `Lean`: 1217 of 1217 files whole, 28566 commands  
  - `tests/elab`: 3130 of 3133 files whole, 51214 of 51296 commands; the other three (`newdo`, `1039`, `frontend_meeting_2022_09_13`) are refused aloud  
  - in no file of these, found by a probe: where a file replaces the elaborator of `open` or `end`, wean reads on by Lean's own effect  
- **Lean's own frontend as WebAssembly** (`bash scripts/wasm.sh wean`): Lean's parser, elaborator, tactics and interpreter, unchanged, compiled by wean's backend, on wean's runtime in Lean; only the start, the stacks and the calls of C's functions are C (`host/host.c`). `data/lean/wean/bin/lean <args>` is called as `lean` is. Its output beside Lean's (`test/backend/compare.sh`):  
  - `tests/elab`, every 80th file: 39 of 39 alike  
  - all four folders in the cloud, the first third as far as reported: 231 of 240 alike, 3 differ, 5 lack something (`notes/cloud/results/read-*.md`)  
  - `tests/compile` and `tests/compile_bench`, every 6th file: 15 alike, 1 needs sockets, 1 left out  
- Next: all of `tests/elab`, `elab_fail` and `compile` through that command in the cloud (jobs `read`), then its causes; sockets, compacted regions and dynamic libraries.  
