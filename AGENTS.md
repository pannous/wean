# wean  

wean is a language on Lean 4's kernel, self-hosted and compiling through WebAssembly instead of C. Its kernel is completely compatible with Lean's; above it stand a parser, elaborator and compiler that read Lean's own `.lean` files and may go beyond Lean.  
https://github.com/pannous/wean  

This codebase is yours: own it as its long-term maintainer, within the principles below. When a rule blocks a clearly better design, say so to the user instead of quietly obeying or breaking it.  

wean starts as a copy of wap (/Users/me/dev/angles/wap), a self-hosted language with its own proof kernel and WebAssembly emitter. From wap's seed the syntax and the kernel change step by step until they are Lean's. At every step wean still compiles itself.  

## What holds  
- **The kernel is Lean's, completely**: the same verdict on every declaration. What Lean's kernel accepts, wean's accepts; what it refuses, wean's refuses. A theorem that wean accepts and Lean refuses is the worst bug and comes before all other work. The source in `lean/` (pinned to the release of the installed toolchain in ~/.elan) and what the installed `lean` answers decide.  
- **Above the kernel there is leeway**: wean may have extensions of its own, and may reach a result by another way, as long as every declaration ends as a term that the kernel checks. An extension adds; it does not change what a Lean file already means.  
- **Lean's files are the measure, not the limit**: Lean's own `.lean` files should read and compile. The meaning counts: a syntax tree or an elaborated term that differs from Lean's only in form is no fault, one that means something else is.  
- **No shortcuts to a verdict**: nothing calls the installed `lean` to answer for wean; `lean` is only the oracle tests compare with. An unsupported form is refused loudly, never skipped or taken as proven. Unproven parts (`sorry`, axioms) are listed as Lean lists them.  
- **General mechanisms**, no special case for one file or one name.  
- **The seed chain never breaks**: a new form enters the compiler's own source only after a seed that knows it is built.  

## Folders  
- `kernel/`: Lean's kernel: levels, terms, reduction, inductive types, the checker of exported declarations (lean4export)  
- `parser/`: Lean's syntax: tokens, parser combinators, the grammar a file adds by `syntax`, `notation` and `macro`, modules and their imports. `parser/builtin.txt` is made by `parser/extract.wap` from Lean's source, never written by hand.  
- `wap/`: the compiler wean is built with, still wap's: parse → rules → bind → type → elaborate → emit. Its parts go as Lean's own replace them (notes/plan.md).  
- `wean/`: wean's own source in Lean syntax, for what Lean itself has not in Lean: kernel, then WebAssembly emitter and runtime. Each file replaces its wap version once wean compiles it.  
- `lib/`: modules that programs import; `scripts/`: builds, seed, counts  
- `test/kernel/`, `test/parser/`: comparisons with Lean; `test/wap/`: the compiler's own tests  
- `lean/`: Lean's source, read only, out of git  
- `probes/`: trial programs. `data/`: generated output only (logs, builds, dumps), out of git. Nothing that is to be kept is developed there.  
- `notes/`: the design: plan.md (order of the steps), parser.md (how a parsed file is printed), progress.md (the latest counts)  

## Build and test  
```bash
bash test/wap/test_hello.sh                    # smoke: the tree's compiler, built from the seed, says hello
bash test/wap/run.sh --wait <area>...          # the compiler's tests of what a change touches
bash test/kernel/compare.sh                    # wean's kernel against Lean's, declaration by declaration
bash test/parser/compare.sh                    # wean's parser against Lean's, file by file
bash test/parser/oracle.sh syntax <file.lean>  # the syntax trees Lean itself makes of a file
bash test/kernel/loop.sh [kernel|parser]       # compares every new commit while work goes on
bash scripts/progress.sh                       # the three counts
scripts/refresh-seed.sh [--check]              # the seed that wap-seed.lock names, from wean's own releases
wap parser/main.wap <file.lean>                # a file read by wean; data/seed comes first in PATH
```
The seed is `wap.wasm` with the types module and kernel it reads, published as `wean-seed-<date>-<sha8>`.  

Progress is measured by the `.lean` files in `lean/` (src/Init, src/Std, src/Lean, tests): how many parse, how many elaborate, how many run with the same output.  

## Tests  
- An outcome test gives wean a Lean file or declaration and compares the answer with Lean's: the verdict, the syntax tree Lean prints, the error and its place, the output. No tests of tables, passes or internal functions.  
- A comparison counts what differs by its cause, and names every case where wean accepts and Lean refuses.  
- A file is alike only when its whole answer is; what was not compared is counted as such, never as alike.  
- Never modify a test to make a problem go away.  
- Commit first, measure after: what a comparison finds is fixed forward.  

## Principles  
- Elegance first: picture the most beautiful, most general code and build that, never the quick hack.  
- No magic constants, numbers or keyword words: a closed set of kinds, states or modes is an `enum`; other fixed values are named at the top of the file.  
- Never repeat code: a list, condition or block written a second time becomes a name used in both places (`scripts/repeated-code.sh <tree>` finds copies).  
- Follow the structure of Lean's own source where it is clean, and name the file a part comes from; the shape of the code is ours.  
- No special cases: a fix is the general rule and holds for the siblings of the example.  
- Refuse, never guess: a plausible wrong answer is the worst bug. What is not supported says so, with the place.  
- Never degrade the input to suit a tool: Lean's files are read as they are.  
- wean's own source uses the full language and reads like a good sample program. A missing language feature is built or reported to wap, not worked round silently.  
- Configure by command-line options, never by environment variables.  
- Comments and notes give the ideal specification, never how it came to be: no "was renamed", "not yet", dates, commits or stories. History is in git.  

## Working here  
- `main` is developed directly in this folder. No worktrees, no branches that live on. Small commits, conventional messages, no agent attribution, pushed to `origin`.  
- The main session implements; tests, comparisons and other long work go to background helpers and to the cloud. It never waits for them: results come in while it goes on, and mistakes are fixed forward.  
- The remote `wap` is for fetching only; its push address is disabled on purpose.  
- wap's fleet rules, its role files in notes/agents and its landing process do not apply here.  
- /Users/me/dev/angles/wap is another project with its own workers: read it, never write to it. A bug of wap's, or a find that would help it, goes to `wap-supervisor` by SendMessage: what, why, the commit here. No status reports.  
- wap comes first on this Mac: at most one heavy run at a time. Disk is short: no full Lean build and no Mathlib without asking.  
- README.md is the user's: propose changes, don't make them.  
- Files named to the user are written with their full path, so that they can be clicked.  
- Questions for the user go through a multiple-choice popup in the day, and into open-decisions.md at night (until 10:00); work goes on meanwhile.  

This main thread should be for implementation. Do all tests and background tasks with background agents or cloud agents, but don't block yourself.  
don't inform the supervisor about the status. I will check here myself. Only tell them if you find something that needs to be fixed in WAP or something that's really interesting and can maybe be cherry-picked from here.  