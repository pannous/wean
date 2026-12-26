# Job address-width  

Both widths are on main (notes/address-width.md, notes/package-image.md, notes/cloud/results/address-width.md: read them completely, and AGENTS.md). The user has decided: **`lean` and `lake` have addresses of 64 bits by default; programs that wean makes stay at 32 unless `--wide` is asked for.** This job makes it so. The results branch is named results/address-width and holds source code too: begin it anew from the newest commit of origin/main, whose hash comes first in the report, and push every finished step there at once, small commits with conventional messages about intent, no attribution to any agent, never to main. Do the setup of notes/cloud/compare.md. To translate wide `lean` takes 12 GB: let nothing else run beside it.  

1. **The design first**, in notes/address-width.md. One wean, one package, in which:  
   - `lean`, `lake`, `leanchecker` and `leanir` are wide, and so is the one image of the library.  
   - What stands on `lean` has the width of `lean`: a module that it loads compiled (`precompileModules`, `--plugin`, `--load-dynlib`) and a program that imports Lean and is linked on it.  
   - Any other program is narrow, unless its package asks for wide. How a package asks is for you to find: a way that Lean's lake reads without harm too, never an environment variable. It is said aloud when a program is linked against its wish.  
   - The narrow runtime and the backend that makes narrow programs are in the package, but the library's files only once. Say what that adds to its size.  
   - The narrow `lean` can still be made, by a switch as `--wide` is now (`--narrow`), with its package `…-narrow`. A name that says nothing is the default one.  
2. **Build it**: `scripts/wasm.sh`, `test/backend/programs.sh` (without a switch the tests ask the default), `.github/workflows/package.yml` (its input `wide` becomes the choice of the width), the notes.  
3. **The host and the programs made for it come together**: `wasm.sh wean` replaces `data/host/host` before the programs are made anew, so a build that ends in between leaves a `lean` that does not start (TODO.md). What is there has to run until the new one is whole.  
4. **Tests**, without a switch and with `--narrow`: `test/backend/{width,image,plugin,foreign,certificates,command,packages}.sh`, `compare.sh test/backend/elab`, `compare.sh --every 20 lean/tests/elab lean/tests/compile`, `compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}`, `probes/certificates/test/run.sh`. Then the package by `test/backend/alone.sh` as in the report before. A program of each kind of step 1 says how wide its addresses are: a new outcome test, in `width.sh` or beside it.  
5. Mathlib with the default `lean`: a plain `import Mathlib` with an image and without, once each, as a check and no measurement.  

Rules: no C beside host/host.c and no Rust, no emitted C; enums and never numbered constants; no special case for one file or name; never change what a test expects and never delete one; no environment variables; refuse aloud what is not supported. Never call the installed `lean` to answer for wean. README.md is the user's: propose sentences in the report.  

If a step cannot be finished, push what holds and write exactly where it stands and what comes next. Write the report to notes/cloud/results/address-width.md on the same branch in the place of the one before: tables first, then what did not work as designed, then the open points.  
