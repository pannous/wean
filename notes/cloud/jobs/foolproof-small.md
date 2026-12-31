# Job foolproof-small  

Test the judge that counts (notes/foolproof-certificates.md, "The judge that counts": read the note completely first) at the newest commit of origin/main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`). Change no program and no test.  

1. `test/backend/counted.sh`, `test/backend/deep.sh` and `deep.sh --wide`: every line, with its steps. Status 134 anywhere is a fault, but in the checks that name it.  
2. The same steps as on a Mac with an ARM processor: `calls 10000` of `deep.sh --wide` takes 2030356 there, by the program's name `/home/user/wean/data/lean/programs/program_Deep`. If it differs, say by how much for each of the four ways.  
3. `probes/certificates/test/run.sh`: exit status and every line that is not `✓`, literally, with what stands below it.  
4. `scripts/wasm.sh kernel --counted`, and with `--wide` too: for the honest proof of `probes/certificates/test/foolproof`, in the folder of the two files, by the names `statement.ndjson` and `proof.ndjson`: status, steps, seconds, peak memory, and the sha256 of both programs and both texts. Three times each. Put the two texts, packed by `xz -9`, and the wide program's `.wasm` beside the report, if together they are smaller than 3 MB, so that a Mac can run the same.  
5. The files of notes/cloud/results/foolproof-small.md and foolproof.md ("The files") against the small judge: only what is not as it was. `number_by_leading_zeros` is to be refused now, and `numParams` from 2^32 on too.  
6. `test/backend/widths.sh`, `width.sh`, `compare.sh` and `alone.sh`: exit status and every line that is not alike. `leanc` is to stand on lean again.  
7. New attacks on what a counted program may do (`COUNTED_WORDS` in host/host.c): can a program made with `--counted` that runs with `--steps` write a file, start or signal a process, read the clock, or learn on which system it runs.  

Write it to notes/cloud/results/foolproof-small.md in place of what stands there, but keep its section "The files" whole, with the commit, tables first, and push it on the branch results/foolproof-small, begun anew from that commit. Push after each number, so that nothing is lost. Report faults with the smallest example.  
