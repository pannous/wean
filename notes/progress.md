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
- Accepted whole, as Lean's own modules have to be; not yet compared one by one: `Init.Core` 3468, `Init.WF` 4376, `Init.Data.List.Basic` 4854, `Init.Data.Array.Basic` 6857, `Init.Omega` 9900, `Init.Data.BitVec.Lemmas` 24996 (139 MB, 130 s CPU, 460 MB).  
- Limits: numerals over 65536 bits and `Lean.reduceBool` give up; both are said aloud.  
- **wean's parser** (`wap parser/main.wap <file.lean>`), its syntax trees beside Lean's, command by command (`test/parser/compare.sh`):  
  - `Init`: 648 of 648 files whole, 39309 commands  
  - `Std`: 488 of 488 files whole, 34078 commands  
  - `Lean`: 1203 of 1217 files whole, 28343 of 28566 commands (parser of 5002cdc)  
  - `tests/elab`: 2734 of 3133 files whole, 43576 of 51296 commands (parser of 5002cdc)  
- Next: the parser through all of `Lean` and its tests, tree by tree beside Lean's (`test/parser/compare.sh`); the kernel through `Init` in the cloud (`notes/cloud/compare.md`).  
