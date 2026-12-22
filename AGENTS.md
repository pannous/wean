# wean  

wean is Lean 4, self-hosted and compiling through WebAssembly instead of C: a completely compatible kernel, then elaborator and compiler, written in its own language. In the end all of Lean's own `.lean` files compile with it.  

It starts as a copy of wap (/Users/me/dev/angles/wap), a self-hosted language with its own proof kernel and WebAssembly emitter. From wap's seed the syntax and the kernel change step by step until they are Lean's. At every step wean still compiles itself.  

## What holds  
- **Lean is the specification.** The source in `lean/` (pinned to the release of the installed toolchain in ~/.elan) and what the installed `lean` answers decide every question of syntax, typing, reduction and naming. wap's wiki does not.  
- **Compatible means the same verdict**: what Lean accepts, wean accepts; what Lean refuses, wean refuses. A theorem that wean accepts and Lean refuses is the worst bug and comes before all other work.  
- **No shortcuts to a verdict**: nothing calls the installed `lean` to answer for wean; `lean` is only the oracle tests compare with. An unsupported form is refused loudly, never skipped or taken as proven. Unproven parts (`sorry`, axioms) are listed as Lean lists them.  
- **General mechanisms**, no special case for one file or one name.  
- **The seed chain never breaks**: a new form enters the compiler's own source only after a seed that knows it is built.  

## How progress is measured  
Of the `.lean` files in `lean/` (src/Init, src/Std, src/Lean, tests): how many parse, how many elaborate, how many run with the same output. One script prints the three counts; notes/progress.md keeps the latest.  

## Working here  
- `main` is developed directly in this folder; commit small steps, conventional messages, no agent attribution.  
- The remote `wap` is for fetching only; its push address is disabled on purpose. There is no other remote until the user names one.  
- wap's fleet rules, its role files in notes/agents and its landing process do not apply here.  
- /Users/me/dev/angles/wap is another project with its own workers: read it, never write to it. A find that would help wap goes to `wap-supervisor` by SendMessage: what, why, the commit here.  
- wap comes first on this Mac: at most one heavy run at a time, none while wap runs its suite, census or a seed build. Disk is short: no full Lean build and no Mathlib without asking.  
- Logs and builds go to `data/`, trial programs to `probes/`; `lean/`, `data/` stay out of git.  
- README.md is the user's: propose changes, don't make them.  
- Questions for the user go through a multiple-choice popup in the day, and into open-decisions.md at night (until 10:00); work goes on meanwhile.  
