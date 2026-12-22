# Progress  

`bash scripts/progress.sh` adds up the reports of the comparisons in the cloud (`notes/cloud/results`). Of Lean's `.lean` files on 2026-12-22:  

| | files | alike |  
|---|---|---|  
| parse (`Init`, `Std`, `Lean`, `tests/elab`) | 5486 | 5483 |  
| library modules accepted by wean's kernel | 2356 | 2356 |  
| Lean's tests elaborated or run | 3749 | 3727 |  
| library modules compiled (`Init`, `Std`, `Lean`, `Lake`), byte for byte | 2512 | 2485 |  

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
  - all of `tests/elab`, `elab_fail`, `elab_bench`, `server_interactive`, `compile` and `compile_bench` in the cloud (`notes/cloud/results/read-*.md`): of 3749 files 3727 alike, 10 differ, 10 are left out as Lean leaves them out, 2 are too slow  
  - of the ten, four fail in the cloud's box with Lean too (no IPv6, no name server, root), three have a word of 32 bits for cause (`float_conversions`, `bv_uint`, `sint_div_overflow`), one the version of OpenSSL, two the kernel's own way of counting (`kernel_maxheartbeats`, `structuralNamedF`)  
- **Module files**: `lean -o`, `--incr-save` and `--incr-load` work; wean writes and reads Lean's files (`Runtime/Compact.lean`, `Region.lean`), byte for byte as Lean, given the options of its release (`COMPILING` in test/backend/compare.sh), but in two cases: in compiled code (`.ir`) a natural number from 2^31 on is an object, as fits 32 bits, for Lean only from 2^63 on; and equal big numbers of a proof may lie in the file once where Lean has them twice, which `compare.sh` calls `same-content` (test/backend/same_content.py).  
- Next: the kernel's speed; numbers of 64 bits; dynamic libraries; compiled code for a file's own functions.  
