# Job main  

Build wean at the newest commit of origin/main and test it. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`, then `wasm.sh lake`), and Mathlib with its built files by the way test/certificates/library.sh fetches them, without its certifying step. Check no certificates anew and change no program.  

1. Tests: `probes/certificates/test/run.sh`, `test/backend/compare.sh test/backend/elab`, `test/backend/certificates.sh`, `test/backend/command.sh`, `test/backend/foreign.sh`, `test/backend/plugin.sh`, `test/wap/test_hello.sh`, and `test/backend/compare.sh --every 20 lean/tests/elab lean/tests/compile`. Exit status of each, and every line that is not right, literally.  

2. Time and peak memory, the second of two runs, wean beside Lean: `lean` on lean/src/Init/Data/BitVec/Lemmas.lean; a file with `import Lean` alone; a `module` file with `import Mathlib` by `--setup` with the public parts, as notes/cloud/results/import-mathlib.md does it; `lake build` of the package of its section 3.  

3. What differs from the last report of this job on main, if there is one.  

Write it to notes/cloud/results/main.md, tables first, with the commit, and push it on the branch results/main, begun anew from that commit. Report faults with the smallest example.  

Known, name them in one line only: the case `signedByWean` of `certificates.sh` needs an index that only the Mac has; `foreign.sh` asks for wasmtime's words "failed deserialization", which Linux says otherwise.  

4. The package of `lake build` in 2 once more in a fresh folder, without `lake-manifest.json` and without `MATHLIB_NO_CACHE_ON_UPDATE`, with Mathlib's folder taken from a copy that Lean's lake built and whose program `cache` has its C in `.lake/build/ir/Cache`: does wean's lake take it over, build `cache`, and go through? Output in full where it does not.  
