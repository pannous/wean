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

## `wap dev` without the playground  
`/Users/me/dev/angles/wean/lib/dev/command.wap` puts `dev.js` of the removed `web/playground` into the page it serves; without it `wap dev` refuses aloud. Nothing uses the module but `test/test_dev.wap` and `test/test_dev_wanted.wap`.  
- **A, recommended**: the module and its two tests go too, wean serves no pages  
- **B** `dev.js` comes back beside the module  
