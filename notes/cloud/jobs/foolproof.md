# Job foolproof  

Test `certificates prove` (notes/foolproof-certificates.md: read it completely first) at the newest commit of origin/main. Do the setup of notes/cloud/compare.md (toolchain, seed, wasmtime, `wasm.sh wean`). Change no program and no test.  

1. `probes/certificates/test/run.sh`, then with `--narrow` only if a narrow wean is there already: exit status and every line that is not `✓`, literally, with what stands below it.  
2. `scripts/certificates.sh prove` for the honest proof of `probes/certificates/test/foolproof`, whole and with `--known Init`: status, output, seconds, and the peak memory of each of the two judges.  
3. The faults of the last report on this job (notes/cloud/results/foolproof.md), each by its own example: does an honest proof come to "all 2 agree: proven", in how many seconds; are all judges gone 2 s after the one who asked got SIGKILL, SIGTERM or SIGINT, with a proof of each kind of its table; do watchers (`/bin/sh`) stay behind after a yes, a no and a limit.  

4. `test/backend/counted.sh` with the host that `wasm.sh` builds: all ✓, so the number of steps is the same as on a Mac with an ARM processor.  

5. The forged files of that report once more, by its section "The files": is each answer the same. New attacks only on what has changed since: the watcher, and `numParams` of 2^32 and more.  

Write it to notes/cloud/results/foolproof.md in place of what stands there, but keep the section "The files" whole, with the commit, tables first, and push it on the branch results/foolproof, begun anew from that commit. Report faults with the smallest example.  
