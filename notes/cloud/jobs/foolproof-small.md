# Job foolproof-small  

Test the judge that counts (notes/foolproof-certificates.md, "The judge that counts": read the note completely first) at the newest commit of origin/main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`). Change no program and no test.  

1. `test/backend/counted.sh` and `test/backend/deep.sh`, then `deep.sh --wide`: every line, with its steps. Status 134 anywhere is a fault: the real stack was full before the counted one.  
2. `probes/certificates/test/run.sh`: exit status and every line that is not `✓`, literally, with what stands below it. The part "the kernel alone" is new.  
3. The small judge, `scripts/wasm.sh kernel --counted` and once more with `--wide`: for the honest proof of `probes/certificates/test/foolproof` the steps, seconds, peak memory and sha256 of `kernel-counted.wasm`. Run it in the folder of the two files, by the names `statement.ndjson` and `proof.ndjson`. Three times each: are the steps the same. On a Mac with an ARM processor `deep.sh --wide` takes 2030356 steps for `calls 10000` where the program's own name is `/home/user/wean/data/lean/programs/program_Deep`: is it the same here.  
4. All forged files of notes/cloud/results/foolproof.md, "The files", against the small judge: status and first line. No one may be `proven`; one that is comes first in the report, with its file.  
5. New attacks on what is new: a statement and a proof that name the same constant with another meaning; a constant that the kernel knows by its name declared otherwise; an axiom beside the three; a constant reached only through a recursor's rule; numbers of lines that repeat, skip or go back; a proof that declares the theorem twice.  
6. Programs by the rule in `wean/Backend/Main.lean` (`registering`): `test/backend/width.sh`, `widths.sh`, `alone.sh`, `programs.sh` and `compare.sh`, by their exit status and every line that is not alike, set against notes/progress.md.  

Write it to notes/cloud/results/foolproof-small.md, with the commit, tables first, and push it on the branch results/foolproof-small, begun anew from that commit. Push after each number, so that nothing is lost. Report faults with the smallest example.  
