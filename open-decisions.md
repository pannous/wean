# Open decisions  

## The elaborator: written anew, or Lean's own files translated once? (2026-12-22)  

Lean's parser, elaborator and compiler front are themselves 1217 Lean files. `notes/plan.md` ends with both ways.  

- **B, recommended**: translate them once with wean's own backend, use that as the first seed, then let wean rebuild them from source until nothing changes, and drop the imported seed. Compatible by construction.  
- **A**: write them anew in wean's language first. No descent from Lean's compiler at any point, at the price of repeating those files with every heuristic matching.  

Not blocking: the kernel, the runtime and the backend come first and serve both.  
