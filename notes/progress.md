# Progress  

`bash scripts/progress.sh` adds up the reports of the comparisons in the cloud (`notes/cloud/results`). Of Lean's `.lean` files on 2026-12-24:  

| | files | alike |  
|---|---|---|  
| Lean's tests elaborated or run | 3749 | 3734 |  
| Lean's tests of Lake and packages | 111 | 102 |  
| Lean's scripts and examples | 219 | 219 |  
| library modules accepted by wean's kernel | 2356 | 2356 |  
| library modules compiled (`Init`, `Std`, `Lean`, `Lake`) to the content of Lean's | 2512 | 2511 |  
| modules of eight packages (Batteries, Aesop, ProofWidgets …) built and tested | 674 | 671 |  
| theorems with a certificate of both kernels (Lean's library, eight packages) | 98356 | 98356 |  
| parse (`Init`, `Std`, `Lean`, `tests/elab`) by the parser in wap | 5486 | 5483 |  

The tests are the measure; that a module file has Lean's very bytes is only a sharp and cheap check.  

- The copy has its own seed (`data/seed`), builds (`data/builds`) and job class: it takes a slot only while wap uses none.  
- The oracle judges any export file by Lean's own kernel (`test/kernel/oracle.sh`): `Init.Prelude`, 1824 declarations, all accepted.  
- **wean's kernel** (`wap kernel/main.wap <file.ndjson>`), its verdicts beside Lean's on 2026-12-22 (`test/kernel/compare.sh`):  
  - the kernel arena, 68 files, 406 declarations: all alike  
  - 703 mutated files, 11512 declarations: all alike but for 2 files that declare a name twice (Lean's reader stops there, wean refuses the declaration and reads on)  
  - 150 crafted inductive declarations: all alike  
  - `Init.Prelude` (1824) and `Init.SizeOf` (2517): all alike  
  - Lean's whole library, in the cloud (`notes/cloud/results/kernel-*.md`): 4808929 declarations of all 2356 modules of `Init`, `Std` and `Lean`, every verdict as Lean's  
  - the same library by the kernel written in Lean, run as WebAssembly: the same 4808929 declarations, every verdict as Lean's  
  - the kernel written in Lean, run as WebAssembly (`WEAN_KERNEL=wean`): 298490 declarations in 2057 files (Lean's modules, crafted and mutated ones), every verdict as Lean's  
- Limits: `Lean.reduceBool` and `Lean.reduceNat` give up, said aloud. Numerals over 128 MB are refused, as Lean does.  
- **wean's parser** (`wap parser/main.wap <file.lean>`), its syntax trees beside Lean's, command by command (`test/parser/compare.sh`):  
  - `Init`: 648 of 648 files whole, 39309 commands  
  - `Std`: 488 of 488 files whole, 34078 commands  
  - `Lean`: 1217 of 1217 files whole, 28566 commands  
  - `tests/elab`: 3130 of 3133 files whole, 51214 of 51296 commands; the other three (`newdo`, `1039`, `frontend_meeting_2022_09_13`) are refused aloud  
  - where a file replaces what a command of Lean's does to scopes or grammar, wean refuses it aloud (`test/parser/test_replaced.sh`)  
- **Lean's own frontend as WebAssembly** (`bash scripts/wasm.sh wean`): Lean's parser, elaborator, tactics and interpreter, unchanged, compiled by wean's backend, on wean's runtime in Lean; only the start, the stacks and the calls of C's functions are C (`host/host.c`). `data/lean/wean/bin/lean <args>` is called as `lean` is. Its output beside Lean's (`test/backend/compare.sh`):  
  - all of `tests/elab`, `elab_fail`, `elab_bench`, `server_interactive`, `compile` and `compile_bench` in the cloud (`notes/cloud/results/read-*.md`): of 3749 files 3734 alike, 5 differ, 10 are left out as Lean leaves them out  
  - of the five, four fail in the cloud's box with Lean too (no IPv6, no name server, root), and one is the version of OpenSSL, of which wean has none  
  - the kernel counts its steps as Lean's does: of 227 theorems 161 take the same number to the step, all others within 2.2% (`probes/kernel/heartbeats.lean`)  
  - of the packages three need C that works on Lean's objects, which is refused aloud (`ffi`, `reverse-ffi`, `rc_sticky`), and six are left out as Lean's suite leaves them out  
  - its command line answers wrong switches and files as Lean's (`test/backend/command.sh`)  
  - a single object holds at most 2 GB, all of a program 4 GB, for addresses have 32 bits; what needs more ends the program  
- **Module files**: `lean -o`, `--incr-save` and `--incr-load` work; wean writes and reads Lean's files (`Runtime/Compact.lean`, `Region.lean`), byte for byte as Lean, given the options of its release (`COMPILING` in test/backend/compare.sh), but in one case: equal big numbers of a proof may lie in the file once where Lean has them twice, which `compare.sh` calls `same-content` (test/backend/same_content.py). Of the library's 2512 modules 2507 are byte for byte Lean's, 4 of the same content, and one (`Lean.Elab.App`) differs from the release's file as the file that the installed `lean` makes does.  
- **Speed** beside Lean, the least of three runs on a shared Mac, in seconds:  

  | file | wean, computing | Lean, computing | wean, waiting | Lean, waiting |  
  |---|---|---|---|---|  
  | `import Lean` | 0.70 | 0.45 | 0.88 | 0.90 |  
  | `cbv_aes` | 4.9 | 3.9 | 5.1 | 3.8 |  
  | `grind_omega_tests` | 7.3 | 5.3 | 7.5 | 5.5 |  
  | `doLogicTests` | 6.9 | 7.5 | 7.1 | 2.8 |  
  | `Init/Data/BitVec/Lemmas` | 21.8 | 23.8 | 22.2 | 5.9 |  
  | `Init/Data/List/Lemmas` | 6.2 | 8.2 | 6.4 | 2.2 |  
  | `Std/Data/DHashMap/Internal/WF` | 2.8 | 3.6 | 2.9 | 0.8 |  

  The computing is about the same; Lean proves the theorems of a file on several cores, wean runs one task at a time (notes/backend.md). Interpreted code takes 1.1 times Lean's instructions (`probes/interpret/calls.lean`).  
- **Without an installed Lean**: wean builds itself, `lake` and the whole library from its seed and Lean's source; of the library's 15112 files 15105 are Lean's byte for byte. Its commands run on that library, and Lean's package and Lake tests there: 90 alike, none differs, 18 not compared (9 fail on the Mac with Lean's `lake` too, 7 are not run by Lean's suite, 2 need C on Lean's objects).  
- **Linking**: a program holds its own modules only and shares `wean.wasm`: 0.8 s in place of 53 s, 56 KB in place of 377 MB, with the same results in all comparisons above.  
- **Plugins**: precompiled modules, `--plugin` and `--load-dynlib` run compiled, with their initializers in Lean's order (`test/backend/plugin.sh`, 22 alike).  
- **Certificates**: `lean --certificates` takes a theorem's proof from a signed index (notes/certificates-in-lean.md); `Init/Data/BitVec/Lemmas.lean` in 4.5 s in place of 22.  
- **Release**: a package for Macs on arm64 with the signed index beside it, tried in a sandbox without this tree and without an installed Lean (14 of 14).  
- Next: certificates for Mathlib; a file's tasks on several cores; a package for Linux; compiled code for a file's own functions.  
