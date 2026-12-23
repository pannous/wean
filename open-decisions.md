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

- **Delete my trial copies of the download?** The folders `try`, `fetched`, `fresh`, `release` and `download-*` in `/private/tmp/claude-501/-Users-me-dev-angles-wean/2bf3f7f4-a769-433c-95bd-79a4e7778b8a/scratchpad` hold unpacked packages and a second tree, all made again by a script or a download. The speed worker's old builds, about 17 GB, belong to it: `/Users/me/dev/angles/wean/data/lean/shared`, `/Users/me/dev/angles/wean/data/lean/self/link` (but for `design.md`) and `w` in the same scratchpad. Recommended: yes.  
