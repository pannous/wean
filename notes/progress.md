# Progress  

| 2026-12-22 | parse | elaborate | run alike |  
|---|---|---|---|  
| of Lean's `.lean` files | 0 | 0 | 0 |  

- The copy has its own seed (`data/seed`), builds (`data/builds`) and job class: it takes a slot only while wap uses none.  
- The oracle judges any export file by Lean's own kernel (`test/kernel/oracle.sh`): `Init.Prelude`, 1824 declarations, all accepted.  
- Next: the kernel's reader and term store (`notes/plan.md`, step 1).  
