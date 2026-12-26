# Job address-width  

Both widths are on main (notes/address-width.md, notes/cloud/results/address-width.md: read both completely, and AGENTS.md). This is what is still missing. The results branch is named results/address-width and holds source code too: begin it anew from the newest commit of origin/main, whose hash comes first in the report, and push every finished step there at once, small commits with conventional messages about intent, no attribution to any agent, never to main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`, `wasm.sh lake`), then both again with `--wide`, and Mathlib with its built files as notes/cloud/results/main.md did it, without its certifying step. Then in this order, each step committed when it holds:  

1. What main has since the last report was only type checked with 64 bits: `test/backend/width.sh`, `test/backend/compare.sh test/backend/elab` and `--every 20 lean/tests/elab lean/tests/compile`, each in both widths, `probes/certificates/test/run.sh` and `test/backend/foreign.sh` in the narrow one. `region_size` must be alike in both. Fix what is not right.  

2. **Mathlib with 64 bits, what the width is for.** A plain file, no `module`, no `--setup`: `import Mathlib` alone; the same with a theorem proven by `ring`, one by `linarith`, one by `simp`, one by `exact?` and `#print axioms` of each; then `lake build` of a package with such a file. wean beside Lean: the same answers? Seconds, the program's own memory and the peak, the lowest of three. With the narrow `lean` the plain import ends with `INTERNAL PANIC: out of memory`: see that it still says so. If wide needs more memory than the box has, say how much it wants and what of it is what.  

3. An option `--wide` for `test/backend/{plugin,foreign,certificates,packages}.sh`, taken once in a place that they share, and their answers with it. Never change what a test expects.  

4. Where the fifth goes that wide `lean` is slower: measure with `perf` and with trials how much is the check of each address, how much the larger objects, how much anything else, on `Init/Data/BitVec/Lemmas.lean`. Build what gains more than 3 % and keeps both widths right; name what does not.  

5. `wasm.sh package` and `kernel` with `--wide`, so that a release can have both: how large is the packed folder of each?  

Rules: no C beside host/host.c and no Rust, no emitted C; enums and never numbered constants; no special case for one file or name; never change or delete an existing test; no environment variables; refuse aloud what a width does not support yet. Never call the installed `lean` to answer for wean. The narrow width stays right after every step.  

If a step cannot be finished, push what holds and write exactly where it stands and what comes next. Write the report to notes/cloud/results/address-width.md on the same branch in the place of the one before: tables first, then what did not work as designed, then the open points. Update notes/address-width.md where something became clearer.  
