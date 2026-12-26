# Job address-width  

Both widths are on main (notes/address-width.md, notes/cloud/results/address-width.md: read both completely, and AGENTS.md). Two things are missing: the tests that 64 bits have not seen, and an image of a package, so that `import Mathlib` maps its files instead of reading them. The results branch is named results/address-width and holds source code too: begin it anew from the newest commit of origin/main, whose hash comes first in the report, and push every finished step there at once, small commits with conventional messages about intent, no attribution to any agent, never to main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`, `wasm.sh lake`), then both again with `--wide`, and Mathlib with its built files as notes/cloud/results/main.md did it, without its certifying step. Then in this order, each step committed when it holds:  

1. **The tests that decide whether 64 bits become the default of `lean`**, each in both widths, side by side as far as the box carries it:  
   - `test/backend/compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}` and `lean/tests/{docparse,misc,server} lean/doc/examples`  
   - `test/backend/compare.sh --every 20 lean/src/Std lean/src/Lean`  
   - `test/backend/compare.sh lean/tests/elab lean/tests/compile`, whole, no sample  
   - `probes/certificates/test/run.sh`, which takes `--wide` as the tests of `test/backend` do (`test/backend/programs.sh`)  

   What differs in one width only is a fault of ours: fix it. What differs in both is named, with its cause. Commit this part of the report and push it before the second step.  

2. **An image of a package.** A plain `import Mathlib` reads 5.8 GB of module files and moves their pointers in each run; `library.image` shows how to map them instead (`wean/Runtime/Image.lean`, `wean/Runtime/Region.lean`). Wanted is the same for any package with its dependencies, by the general mechanism, no word on Mathlib in the source:  
   - It is made only when someone asks for it by a command, for it takes as much disk again as the files. Say in the report which command fits best and why.  
   - The memory is 16 GB at most and the library's image is in it: say how the places are shared out, and what is said when they do not suffice.  
   - A module file that is no longer the one the image was made of is read as without an image, and that is said aloud once, with the file. The same for `library.image`, which is silent there today (TODO.md).  
   - The answers are the same with and without it, byte for byte.  
   - Measure `import Mathlib` alone and with `exact?`, beside Lean and beside wean without the image: seconds, own memory, peak, the lowest of three, and how long the image takes to make and how large it is.  

   Write the design into notes/address-width.md or a note of its own before you build it. If a trial shows that it gains less than a fifth of the time, stop there and report the numbers.  

Rules: no C beside host/host.c and no Rust, no emitted C; enums and never numbered constants; no special case for one file or name; never change what a test expects and never delete one; no environment variables; refuse aloud what a width does not support yet. Never call the installed `lean` to answer for wean. The narrow width stays right after every step.  

If a step cannot be finished, push what holds and write exactly where it stands and what comes next. Write the report to notes/cloud/results/address-width.md on the same branch in the place of the one before: tables first, then what did not work as designed, then the open points.  
