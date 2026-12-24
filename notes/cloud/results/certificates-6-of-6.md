# certificates: Init Std Lean Lake.All Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets Mathlib, part 6 of 6  

By wean c1a2233 and lean 4.34.1, Linux x86_64, 4 processes at a time: wean 1119 s lean 303 s; 0 failed. 2026-12-24 19:19:21.  

```
wean c1a2233, wean.cwasm 18b99244d9a11ad98cf0b6e975fcf041edf503a8e3bac2f65b95742b788dc014, certificates a73c6555ccac6a61606fbc6be6d961774979526459bf4b692fd134bff3b77212:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 1780 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 1780 s of checking
lean 4.34.1, libleancpp.a fdcc2c28ec7fa0d2470a0329e53f1f9a699984e82497f08cdfc1cef77688bba2, certificates bf12d11e1d716a414c0073a37ed4bd67addbba3cb265cba38a2b4a906165d7c1:
Mathlib: 1909 modules, 66216 theorems, 0 without a record, 333 s of checking
all: 1909 modules, 66216 theorems, 0 without a record, 333 s of checking
0 differences between the checkers
certificates-6-of-6-wean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 4 s
done in 397 s
peak 1248 MB
certificates-6-of-6-wean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 6 s
done in 525 s
peak 1403 MB
certificates-6-of-6-wean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 7 s
done in 710 s
peak 1497 MB
certificates-6-of-6-wean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 5 s
done in 285 s
peak 1520 MB
certificates-6-of-6-wean-survey.log:
peak 2057 MB
peak 2057 MB
certificates-6-of-6-lean-0.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 37303 constants in 2190 other modules, found in 2 s
done in 87 s
peak 1068 MB
certificates-6-of-6-lean-1.log:
11459 modules, 478 of 11459 to check, surveyed in 0 s
they reach 39797 constants in 2224 other modules, found in 2 s
done in 103 s
peak 1216 MB
certificates-6-of-6-lean-2.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 45905 constants in 2640 other modules, found in 3 s
done in 138 s
peak 1310 MB
certificates-6-of-6-lean-3.log:
11459 modules, 477 of 11459 to check, surveyed in 0 s
they reach 43386 constants in 2598 other modules, found in 2 s
done in 67 s
peak 1243 MB
certificates-6-of-6-lean-survey.log:
peak 875 MB
peak 875 MB
packed: 6791704 bytes
module files: 8963 olean, 1931 MB; 8943 olean.server, 107 MB; 2 olean.trace, 0 MB; 8943 olean.private, 3808 MB; 
```

## By hand  

66216 theorems of 1909 modules of Mathlib, 0 without a record, 0 differences, no process failed.  

**Records that name a theorem as an axiom: 0**, by either checker. Every record of both was read: none names anything but propext, Quot.sound and Classical.choice.  

### Against the records of this part made by 192fcab  

The same 66216 theorems with the same statements, by both checkers. The axioms of 49 theorems changed, and these are the 49 that named one of ten lemmas as an axiom before: the lemma is gone from each, and nothing came to any. No other record names other axioms than before, so in this part no record had named too little for this reason.  

### Seconds and memory  

| process | wean, seconds | wean, peak MB | Lean, seconds | Lean, peak MB |  
|---|---|---|---|---|  
| survey | about 400 | 2057 | about 165 | 875 |  
| 21/24 | 397 | 1248 | 87 | 1068 |  
| 22/24 | 525 | 1403 | 103 | 1216 |  
| 23/24 | 710 | 1497 | 138 | 1310 |  
| 24/24 | 285 | 1520 | 67 | 1243 |  

Seconds of checking, all processes together: wean 1780, Lean 333.  

### The box  

The one of part 5, whose report has the steps of the setup and what did not work as written. `nproc` 4, 16087 MB. This part took 1444 s, with a survey of its own by each checker, and 0.5 GB of disk: 29347 MB used after it. `df -h .`: 29G used, 41G free. `du -sh data/certificates/mathlib`: 7.3G.  
