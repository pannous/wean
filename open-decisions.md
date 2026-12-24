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

- **Delete my trial copies of the download?** The folders `try`, `fetched`, `fresh`, `release` and `download-*` in `/private/tmp/claude-501/-Users-me-dev-angles-wean/2bf3f7f4-a769-433c-95bd-79a4e7778b8a/scratchpad` hold unpacked packages and a second tree, all made again by a script or a download. The speed worker's old builds, about 17 GB, belong to it: `/Users/me/dev/angles/wean/data/lean/shared`, `/Users/me/dev/angles/wean/data/lean/self/link` (but for `design.md`) and `w` in the same scratchpad. Also `/Users/me/dev/angles/wean-certificates`, the folder of the merged certificates branch: 11 GB of builds and a copy of Lean's source; its commits are all on main. And the withdrawn release candidates `/Users/me/dev/angles/wean/data/lean/self/candidate/files-withdrawn` and `files-second`. Recommended: yes.  

## The signing key for certificates  
wap-supervisor passed on that you agreed to a key of wean's own, the private half on this Mac. As it is a key that others trust, it is made only on your word here. What would be done:  
- Recommended: `ssh-keygen -t ed25519` makes `~/.ssh/wean_certificates` (private, readable by you alone, never in git), and `probes/certificates/wean_certificates.pub` goes into git and to wap.  
- Until then the records stay unsigned, and wap does not take them.  

## README: the Status section  
It says "Just begun: wean does not run Lean programs yet", which is out of date. Proposed in its place, all else unchanged:  

> wean runs Lean: Lean 4.34.1's own frontend, unchanged, compiled by wean to WebAssembly, on a kernel and runtime of wean's own.  
> 1. **Kernel**: the verdict of Lean on all 4.8 million declarations of Lean's library  
> 2. **Compiler and runtime**: no C is emitted; the only C is the host, [host.c](host/host.c)  
> 3. **Lean's tests**: 3734 of 3749 files answer as Lean's; five differ, four of them for the machine they ran on, ten are left out as Lean leaves them out  
> 4. **Packages**: batteries, aesop, proofwidgets and five others build with wean's `lake`; 671 of 674 files alike, three left out  
> 5. **Not done**: C code that works on Lean's own objects is refused; one program holds at most 4 GB; elaborating with tactics takes 1.5 to 1.7 times as long as Lean  
> 6. **In progress**: wean's own parser, which reads all of Init, Std and Lean, and [certificates](notes/certificates.md)  
>  
> Download: [releases](https://github.com/pannous/wean/releases). The counts: [notes/progress.md](notes/progress.md).  

## Mathlib's certificates: where its built files may come from  
The cloud's boxes reach only github.com and pannous.com; Mathlib's built files lie on cache.mathlib.org, so the trial part was refused.  
- Recommended: add `cache.mathlib.org` to the allowed hosts of the cloud environment "Pannous" (claude.ai/code, settings of the environment). Then the trial starts again by itself.  
- Or a GitHub Actions workflow in pannous/wean, whose machines have an open network: a new workflow file and the repo's minutes.  
- Or Mathlib built from its source in the cloud: no new host, but very long.  

## A fault of Lean itself: report it?  
Official Lean 4.34.1 takes its own compiled function where a file, without importing it, defines another one of the same name (`Lean.Json.isNull`). `native_decide` then proves `False`; `#print axioms` names the axiom of `native_decide`, so no proof without that axiom is touched. Six lines show it: `/Users/me/dev/angles/wean/probes/native_names/native_names.lean`. Whether it is known already was not looked up.  
- Recommended: look for it among Lean's issues, and if it is not there, report it at github.com/leanprover/lean4 in your name, the text shown to you first.  
- wean answers as Lean does here. Its certificates are not touched: they refuse `native_decide`.  
