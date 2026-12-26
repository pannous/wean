# Addresses of 64 bits beside those of 32, second part  

Job `notes/cloud/jobs/address-width.md`, begun at 36bc4aba21dfe06deed44988cad7c529b9b5a006, on the branch `results/address-width`. Lean 4.34.1, Mathlib v4.34.1 (d13f23b), Wasmtime 51.0.2, Linux x86_64, 4 processors, 15.7 GB, 2026-12-26. "Own" memory is `RssAnon` at its peak, without the mapped files; MB are of 2^20 bytes.  

**In short**: a plain file with `import Mathlib` goes through in the wide form, with Lean's answers, in 12.5 s and 6.3 GB; the narrow one still ends with `out of memory`. All tests that were asked give the same in both widths. Of the fifth that wide is slower, a little under half is the check of each address. Large pages make both widths faster by about a twentieth and are built.  

## The steps  

| step | state | minutes | disk in use after it |  
|---|---|---|---|  
| setup: zstd 0.1, toolchain 0.2, seed 0.4, Lean 0.2, its source 1.1, wasmtime, `wasm.sh wean` 15.0, `lake` 0.3 | as the note says | 17.3 | 30.1 GB (9.3 before) |  
| `wean --wide` 6.9, `lake --wide` 0.4 | | 7.2 | 33.4 GB |  
| Mathlib with its built files, beside the build | | 1.6 | 7.4 of these |  
| 1. what was only type checked | right | 13, of these `run.sh` 10 | 33 GB |  
| 2. Mathlib | right | 15 | 33 GB |  
| 3. `--wide` for the tests | done | 5, 2, 1 and 10 (`certificates`, `plugin`, `foreign`, `packages`) | 39 GB |  
| 4. the fifth | measured, large pages built | 60 of measuring, 21 to build again | 40 GB |  
| 5. `kernel` and `package` | done | library 20, kernels 4.3, both widths built again on it 14, packages 15 | 54 GB |  

## 1. and 3. Tests  

| | narrow | wide |  
|---|---|---|  
| `test/backend/width.sh` | right, for both | |  
| `compare.sh test/backend/elab`, `region_size` among them | 14 alike | 14 alike |  
| `compare.sh --every 20 lean/tests/elab lean/tests/compile` | 160 alike of 160 | 160 alike of 160 |  
| `probes/certificates/test/run.sh` | 65 ✓ | not asked |  
| `test/backend/foreign.sh` | 1 known line | the same line |  
| `test/backend/plugin.sh` | 26 alike | 26 alike |  
| `test/backend/certificates.sh` | 1 known case of 29 | the same case |  
| `test/backend/command.sh` | 13 alike | 13 alike |  
| `test/backend/packages.sh`, 8 packages | 673 alike, 3 left out | 673 alike, 3 left out |  
| the kernel on `Init.Data.List.Basic`, 4854 declarations | 2.1 s, 250 MB | the same verdicts, 2.4 s, 324 MB |  

No fault was found in what was only type checked, so nothing was to be fixed. The known lines: `foreign.sh` asks for wasmtime's words "failed deserialization", which Linux says otherwise; `signedByWean` needs an index that is on the Mac alone. The first three rows and `foreign.sh --wide` ran again after the host asked for large pages, the first three and `plugin.sh --wide` also with the last programs; the others ran once.  

`--wide` is taken in one place, `test/backend/programs.sh`, which gives every script the folder of the programs, of wean and of Lean. It is the first argument. No expected answer was changed. In `packages.sh` what wide wean builds stands in `data/packages/wide`, for `same_build.py` asks for folder names of one length; Lean's side is made once for both. So the modules are compared after the package's commands and no longer before: `runLinter` and `MainUnusedTransitiveImports` are made by these alone, and Lean's side had them from the wide run when narrow's had not, which said `not-made` twice. Two modules more are compared in each run. After wean was built again, the first wide run differed by two notices that a program was linked anew, as is meant; the run after it did not.  

## 2. Mathlib  

Files without `module`, called without `--setup`. Three runs each in turn, the lowest; exits are all 0, and **the output is Lean's byte for byte** in each.  

| | wide: s | own, MB | peak, MB | Lean: s | own, MB | peak, MB |  
|---|---|---|---|---|---|---|  
| `import Mathlib` alone | 12.5 | 6273 | 7568 | 4.7 | 429 | 6607 |  
| and a theorem by `ring` | 11.8 | 6281 | 7240 | 4.9 | 438 | 6632 |  
| by `linarith` | 11.8 | 6283 | 7311 | 4.7 | 434 | 6629 |  
| by `simp` | 12.3 | 6279 | 7445 | 5.4 | 436 | 6609 |  
| by `exact?` | 35.8 | 7885 | 9052 | 18.1 | 2286 | 8433 |  
| `lake build` of a package with all four, once | 57.5 | 7868 | 8792 | 27.5 | 2272 | 8388 |  

`#print axioms`: `propext, Classical.choice, Quot.sound` for the first three, `propext` for `exact?`, which finds `Nat.le_of_dvd k h`. Both lakes built `Importing` alone (`[8924/8925]`), with the same messages and the same `.olean` and `.ilean`. The first run of the import, before the files were in the system's cache, took 20 s; Lean's 9 s.  

Narrow, the plain import: `INTERNAL PANIC: out of memory` after 7.5 s, exit 1, as before.  

**What the memory is**: the module files of Mathlib and its packages are 5849 MB (`.olean` 1841, `.olean.server` 102, `.olean.private` 3632, `.ir` 272, `.ir.sig` 2). A plain import reads every part of every module; wean reads them into its memory and moves their pointers, so all of it is its own. The other 0.4 GB are what Lean takes too. Lean maps the files where their pointers are right already, so to it they are the system's cache, which can be given up. A box with less than about 8 GB free will not do.  

**What the time is** (`perf`, samples of one run, so parts of it are rough): 30 % moves the files' pointers and reads them, 20 % is Lean's `finalizeImport`.  

## 4. Where the fifth goes  

`Init/Data/BitVec/Lemmas.lean`. The processor's counters are not to be had on this box, so the parts are from trials.  

| three runs each in turn, the lowest | s |  
|---|---|  
| narrow | 40.1 |  
| wide | 49.3 |  
| wide, compiled without any check of an address | 45.3 |  

- **The check of each address**: 4.0 s of the 9.2, that is 44 % of the gap and 8 % of wide's time. For the trial Wasmtime was built once from its source with the check left out; it is no part of the tree. The code is 71 MB smaller without it.  
- **The larger objects and the rest**: 5.2 s, 56 %. `perf` finds it spread over all functions, first `dropFields` (519 samples narrow, 650 wide), `newSmallConstructor` (372, 479), `moveWords` (33, 68) and `allocate` (102, 129): where new memory is taken and where the count of an object is read that was not looked at for long.  

What was tried, five rounds in turn:  

| | lowest, s | median, s | |  
|---|---|---|---|  
| narrow before | 40.8 | 41.6 | |  
| narrow with large pages | 37.8 | 40.0 | −7 %, −4 %: **built** |  
| wide before | 49.4 | 50.7 | |  
| wide with large pages | 46.8 | 47.3 | −5 %, −7 %: **built** |  
| wide with large pages and a constant bound | 46.5 | 48.3 | −1 %, +2 %: left out |  

- **Large pages** (`host/host.c`): Linux gives pages of 2 MB where a program asks. The host asks for them for the memory of every program; it takes 4 to 8 MB more. A Mac has no such call and stays as it is.  
- **A constant bound**, by a memory that has its largest size from the start: a first trial of three runs said 5 %, so it was built and pushed; the five rounds above showed that this was the box's noise, and it was taken back.  

After it, both widths and Lean, three runs in turn, the lowest:  

| | narrow | wide | wide / narrow | Lean |  
|---|---|---|---|---|  
| `Init/Data/BitVec/Lemmas.lean` | 37.5 s, 318 MB | 45.3 s, 421 MB | 1.21, 1.32 | 13.3 s, 515 MB |  
| `Init/Data/List/Lemmas.lean` | 12.3 s, 169 MB | 14.6 s, 218 MB | 1.19, 1.29 | 3.5 s, 220 MB |  
| `import Lean` alone | 0.86 s, 123 MB | 1.05 s, 158 MB | 1.22, 1.28 | 0.74 s, 110 MB |  

These wide numbers are with the constant bound, which changes them by no more than the noise. **The gap itself is not smaller**: both widths gained alike.  

## 5. A release of both  

| MB | narrow | wide |  
|---|---|---|  
| the packed folder, `.tar.xz` | 1046 | 1063 |  
| the folder | 5192 | 5955 |  
| … `bin`, the programs | 641 | 757 |  
| … `lib/lean`, the library's files | 2561 | 2568 |  
| … `library.image` | 1470 | 2030 |  
| … `lib/wean`, what makes programs | 479 | 559 |  

Both were tried by `test/backend/alone.sh` where neither the tree nor elan nor a network is there (`unshare -mn`): all 14 trials ✓ with each. The wide one read the file with the four theorems on `import Mathlib` there too, with the same answers. The script's line that elan's folder is open is the empty folder that stood in its place.  

- `wasm.sh kernel --wide` makes `data/lean/wide/programs/kernel`.  
- `package`, `archive` and `notes` take `--wide`; the folder is named `…-wide`. The backend in it is wide as well, so that it can map the only image that is there. Lean's library is built once and serves both.  
- `publish --wide` is refused still: it was not to be tried from here. Packed, a release of both is 17 MB more than twice the narrow one.  

## What did not go as designed  

1. **The packages of this box are not for others.** Its glibc is 2.39, and `package` rightly refuses a host that asks for more than 2.28; the workflow builds in an old system. To measure and try them, a copy of the script with that one number changed made them, and was removed again.  
2. The message of the commit fafa762 says that the kernel builds. At that time only its WebAssembly was made; the machine code and the verdicts came after, and are right.  
3. The seconds of this box drift by 5 to 10 % between rounds. Only runs in turn are compared here.  
4. The branch had one commit more than main, of the run before (`ec242ce`, on a fresh clone from the locked seeds: both widths, the same hello). It is merged, not overwritten.  

## Open points  

- **Mathlib's 5.8 GB are read and moved in each run.** An image of a package, made once as the library's is, would only map them: what reading and moving them takes is saved, and it is memory that the system may give up. It costs as much disk again, and who makes it, and when, has to be decided.  
- Each package holds the library twice, as Lean's files and as the image. In the wide one the two are the same objects but for their pointers, so one could be made of the other where it is unpacked.  
- `scripts/wasm.sh publish --wide`, and `.github/workflows/package.yml` with both widths.  
- Not tried in wide: `lean/tests/lake`, the areas Std and Lean of the library, `probes/certificates/test/run.sh`, a Mac or ARM. Large pages were not tried on ARM, nor on a system that gives them to nobody.  
- A program of more than 16 GB ends with `out of memory`.  

## The box  

`zstd`, `patchelf` and `linux-tools-generic` (for `perf`) came by `apt-get install`. The seed's 404 for Linux is as the note says.  
