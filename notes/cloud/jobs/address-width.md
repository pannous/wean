# Job address-width  

Its results branch is named results/address-width and holds source code too; push every finished step there at once, small commits with conventional messages about intent, no attribution to any agent, never to main. Begin at commit f8b55c9db of origin/main. Read AGENTS.md, notes/address-width.md (the design: follow it, and where it proves wrong say why in the report), notes/backend.md, wean/Backend/{Layout,Pattern,Wasm,Emit}.lean and wean/Runtime/{Instructions,Memory,Region,LongForm,Image}.lean completely. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`, `wasm.sh lake`), without Mathlib and without certificates. Before any change keep the sha256 of the narrow (32-bit) programs: hello, five programs of lean/tests/compile, libleancpp and wean.cwasm's wasm, and time one full build. Then in this order, each step committed when it holds:  

1. one place in the emitter that says what an address is, how it is loaded, stored, added and compared, and where fields lie, with the width as a value of an enum `narrow | wide`; the narrow programs must stay byte for byte the same (for the runtime: the same as before the change of its own source, or each difference explained).  

2. `scripts/wasm.sh make --wide` and the runtime compiled for wide: a program that says hello, then lean/tests/compile by test/backend/compare.sh with an option for the width. The wide layout is exactly that of lean/src/include/lean/lean.h on a 64-bit machine.  

3. Lean's library and `lean` itself in the wide form, `#eval 1+1`, `import Lean`, test/backend/elab and a tenth of lean/tests/elab, every difference from narrow by its cause.  

4. Measure narrow against wide, on the same box, three runs each and the lowest: `lean` on lean/src/Init/Data/BitVec/Lemmas.lean, on lean/src/Init/Data/List/Lemmas.lean and on a file with `import Lean` alone, in seconds and peak memory, the sizes of the programs, and the seconds of the build.  

5. If time is left: module files of the wide form moved instead of converted, as the note says.  

Rules: no C beside host/host.c and no Rust, no emitted C; enums and never numbered constants; no special case for one file or name; never change or delete an existing test; no environment variables; refuse aloud what a width does not support yet. Never call the installed `lean` to answer for wean.  

If a step cannot be finished, push what holds, with the narrow width whole and its tests right, and write exactly where it stands and what comes next. Write the report to notes/cloud/results/address-width.md on the same branch: tables first, then what did not work as designed, then the open points. Update notes/address-width.md where the design became clearer.  
