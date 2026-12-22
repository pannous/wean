# Notes  

- 2026-12-22: Lean 4.34.1's kernel computes `Nat.add`… by name and never checks that they are defined that way, so it accepts files that forge `Nat.beq` or `Nat.pow` and prove `False` from it (`data/lean-kernel-arena/tests/bad-prelude/forged-*`, which the arena expects refused). wean gives Lean's verdict; the names are only safe over the real `Init.Prelude`. wap binds the shortcuts by theorems and is not open to this.  
- 2026-12-22: lean4export 4.34.0's `examples/Nat.add_succ.ndjson` is in format 3.0 and its own parser cannot read it.  
