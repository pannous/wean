# Job foolproof  

Test `certificates prove` (notes/foolproof-certificates.md: read it completely first) at the newest commit of origin/main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`). Change no program and no test.  

1. `probes/certificates/test/run.sh`, then with `--narrow` only if a narrow wean is there already: exit status and every line that is not `✓`, literally, with what stands below it.  
2. `scripts/certificates.sh prove` for the honest proof of `probes/certificates/test/foolproof`, whole and with `--known Init`: status, output, seconds, and the peak memory of each of the two judges.  
3. Try to deceive it: at least ten attacks of your own that no test has, against the whole file and against one with `--known Init` (the text of the file, names, numbers, universe levels, inductive types, literals, the first line, the limits, processes that outlive the one who asked). Say for each what it answered. A false theorem that is taken as proven is the worst that can be found: give the file.  

Write it to notes/cloud/results/foolproof.md, tables first, with the commit, and push it on the branch results/foolproof. Report faults with the smallest example.  
