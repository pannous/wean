# Progress  

`bash scripts/progress.sh` adds up the reports of the comparisons in the cloud (`notes/cloud/results`). Of Lean's `.lean` files on 2026-12-22:  

| | files | alike |  
|---|---|---|  
| parse (`Init`, `Std`, `Lean`, `tests/elab`) | 5486 | 5483 |  
| library modules accepted by wean's kernel | 2356 | 2356 |  
| Lean's tests elaborated or run | 3549 | 3486 |  
| library modules compiled, byte for byte | 2356 | 57 of 58 sampled |  

- The copy has its own seed (`data/seed`), builds (`data/builds`) and job class: it takes a slot only while wap uses none.  
- The oracle judges any export file by Lean's own kernel (`test/kernel/oracle.sh`): `Init.Prelude`, 1824 declarations, all accepted.  
- **wean's kernel** (`wap kernel/main.wap <file.ndjson>`), its verdicts beside Lean's on 2026-12-22 (`test/kernel/compare.sh`):  
  - the kernel arena, 68 files, 406 declarations: all alike  
  - 703 mutated files, 11512 declarations: all alike but for 2 files that declare a name twice (Lean's reader stops there, wean refuses the declaration and reads on)  
  - 150 crafted inductive declarations: all alike  
  - `Init.Prelude` (1824) and `Init.SizeOf` (2517): all alike  
  - Lean's whole library, in the cloud (`notes/cloud/results/kernel-*.md`): 4808929 declarations of all 2356 modules of `Init`, `Std` and `Lean`, every verdict as Lean's  
- Limits: numerals over 65536 bits and `Lean.reduceBool` give up; both are said aloud.  
- **wean's parser** (`wap parser/main.wap <file.lean>`), its syntax trees beside Lean's, command by command (`test/parser/compare.sh`):  
  - `Init`: 648 of 648 files whole, 39309 commands  
  - `Std`: 488 of 488 files whole, 34078 commands  
  - `Lean`: 1217 of 1217 files whole, 28566 commands  
  - `tests/elab`: 3130 of 3133 files whole, 51214 of 51296 commands; the other three (`newdo`, `1039`, `frontend_meeting_2022_09_13`) are refused aloud  
  - in no file of these, found by a probe: where a file replaces the elaborator of `open` or `end`, wean reads on by Lean's own effect  
- **Lean's own frontend as WebAssembly** (`bash scripts/wasm.sh wean`): Lean's parser, elaborator, tactics and interpreter, unchanged, compiled by wean's backend, on wean's runtime in Lean; only the start, the stacks and the calls of C's functions are C (`host/host.c`). `data/lean/wean/bin/lean <args>` is called as `lean` is. Its output beside Lean's (`test/backend/compare.sh`):  
  - `tests/elab`, `elab_fail`, `compile` and `compile_bench` in the cloud (`notes/cloud/results/read-*.md`, three parts of different commits): 3414 of 3549 alike; most of the others lacked parts of the runtime that are there now  
  - every 12th file of `tests/elab` and `elab_fail`, all of `compile`, on this Mac: 265 of 267 alike, the other two repaired since  
  - Lean's tests of timers, sockets, names of the net, signals and processes: 60 alike, 1 too slow (`http_server_tcp`)  
- **Module files**: `lean -o`, `--incr-save` and `--incr-load` work; wean writes and reads Lean's files (`Runtime/Compact.lean`, `Region.lean`), byte for byte as Lean, given the options of its release (`COMPILING` in test/backend/compare.sh), but in two cases: where the compiler notes that a number is small with 64 bits, and where two terms of an inductive type differ only in the names of bound variables; to the kernel these are one, and its recursor has the names of the first. `compare.sh` calls the latter `same-content` (test/backend/same_content.py).  
- Next: the three `read` parts again at one commit; dynamic libraries; compiled code for a file's own functions.  
