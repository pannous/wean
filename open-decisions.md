# Open decisions  

## The elaborator: written anew, or Lean's own files translated once? (2026-12-22)  

Lean's parser, elaborator and compiler front are themselves 1217 Lean files. `notes/plan.md` ends with both ways.  

- **B, recommended**: translate them once with wean's own backend, use that as the first seed, then let wean rebuild them from source until nothing changes, and drop the imported seed. Compatible by construction.  
- **A**: write them anew in wean's language first. No descent from Lean's compiler at any point, at the price of repeating those files with every heuristic matching.  

Not blocking: the kernel, the runtime and the backend come first and serve both.  

## Forged `Nat` functions: Lean's verdict or a refusal?  
Lean 4.34.1 computes `Nat.add` and its like by name and accepts files that define them otherwise, so `False` can be proven there (notes.md). AGENTS.md asks for Lean's verdict.  
- **A** Lean's verdict, with a loud warning line for each such constant that is not the real one (what wean does until decided)  
- **B, recommended** (also wap-supervisor's wish): refuse it, listed as the one known difference from Lean  

## An export file with bytes that are no text: Lean's verdict or a refusal?  
Lean's reader puts `�` for such bytes and accepts the declaration; the kernel arena asks for a refusal (`name-invalid-byte`, `name-utf8-surrogate`, [Lean's issue 16877](https://github.com/leanprover/lean4/issues/16877)).  
- **A, recommended** (what the kernel in Lean does): refuse the file, with the place; two known differences from Lean, both stricter  
- **B**: read on with `�`, as Lean and the kernel in wap do  

## `test/backend/foreign.sh`: accept wasmtime's other words for a cut program? (2026-12-26)  
The test wants "failed deserialization" for a program that this host cannot run. On Linux the cut falls elsewhere and wasmtime says "failed to parse section headers"; the host's answer is right both times.  
- **A, recommended**: ask only for `Error: this host cannot run <program>: ` and some reason after it  
- **B**: leave the test, and count that line as known on Linux  
