# 64 bits for `lean` and `lake`, 32 for the programs  

Job `notes/cloud/jobs/address-width.md`, on the branch `results/address-width`, begun at 8424fbcb8cee25beaf8aacd6fc2e9926d4774bda and put on 756ab5ce5 when main went on. Lean 4.34.1, Mathlib v4.34.1 (d13f23b), Wasmtime 51.0.2, Linux x86_64, 4 processors, 15.7 GB, 2026-12-26. MB are of 2^20 bytes.  

**In short**: `scripts/wasm.sh wean` makes a wide `lean` with lake and all tools, and programs that do not import Lean stay narrow. A package asks for wide with `moreLinkArgs = ["-m64"]`. One package serves both widths and is 770 MB smaller than the wide one before. All tests of the job are right in both widths; one line is missing for an index that is on the Mac alone. A new wean takes the place of the old one whole; a build that was killed left the old one running.  

## The steps  

| step | state | minutes | disk in use after it |  
|---|---|---|---|  
| setup: zstd, toolchain, seed, Lean, its source, wasmtime | as the note says | 1.7 | 14.4 GB (9.1 before) |  
| 1. the design, `notes/address-width.md` | written | | |  
| 2. `wasm.sh build`: the seed's backend and both runtimes | new | at least 17, the first try was cut at 10 and went on | 22 GB, with a second tree for comparison |  
| 2. `wasm.sh wean`, lake and tools in it | wide | 4.4 | 33 GB, with Mathlib's 7.6 |  
| 2. `wasm.sh wean --narrow` | narrow | 3.9 | 36 GB |  
| 3. a killed build | the old wean runs | | |  
| 4. the tests, both widths beside each other, two runners each, and `packages.sh` | right | about 75 | 56 GB |  
| 4. Lean's library for the package, in a tree of its own, beside the tests | 2529 jobs | about 30, a restart of the box in between | 44 GB |  
| 4. wean on it, the package | | 12, 0.1 | 53 GB |  
| the wean again, with the last script | both current | 5.0 | 53 GB |  
| 5. Mathlib: its files 1, the check | right | 7 | 53 GB, 5.7 of them the image |  

## 1. What has which width  

| | addresses | how the test asks |  
|---|---|---|  
| `lean`, a module that it loads compiled | 64 | `#eval` of the target, compiled and interpreted |  
| `lake` | 64 | a script of the lakefile |  
| `leanchecker`, `leanir`, `leanc` | 64 | they import `lean`'s functions by its stamp |  
| a program that imports Lean | 64 | it says so |  
| any other program | 32 | it says so |  
| one with `-m64` | 64 | it says so |  
| a program on Lean with `-m32`, or with `-m64` on a narrow wean | that of `lean` | said at the link, and lake shows it |  

`test/backend/widths.sh` is new: 24 checks, 22 with `--narrow`.  

- **How a package asks**: `-m64` is the word that C's compilers have for it. Lean's own lake gives it to its `clang`, where it changes nothing: tried here with Lean's lake for a program and a precompiled library, and its `clang` takes it for ARM and for Macs too. The message for the other case: `wean: … has addresses of 64 bits, not of 32 as it asks: it stands on Lean's own library, which this wean has compiled for 64`.  
- **Who decides**: the backend, for only it knows whether a program goes on the library. It gets both runtimes (`--runtime`, `--runtime-on`) and answers with the width.  
- **What was built before goes on**: a package with precompiled modules of the old narrow wean was opened with the wide one. Its libraries were linked anew when they were loaded, once, and lake built the rest.  
- **Narrow programs are the same bytes as before** (`test/backend/width/numbers.lean`, the `.wasm`).  

## 2. The package  

| MB | wide before | now, both widths |  
|---|---|---|  
| the folder | 5955 | 5185 |  
| … `bin` | 757 | 757 |  
| … `lib/lean` | 2568 | 2184 |  
| … `library.image` | 2030 | 2030 |  
| … `lib/wean`, what makes programs | 559 | 172 |  
| …… of it the narrow runtime | | **70** |  

**Both widths cost 70 MB**: wean's own modules once more, elaborated for 32 bits. The backend that makes narrow programs costs nothing, for it is the one that is there. It stands on `lean` now and has 4 MB; before it brought all of Lean's code once more.  

`test/backend/alone.sh`, without the tree, elan's folder or a network (`unshare -mn`): all 24 trials ✓, five of them new, which ask for the widths. Its line that elan's folder is open is the empty folder in its place.  

## 3. A build that ends in between  

Tried with a host of another memory reservation, which refuses the programs that are there:  

| the build was ended | `lean` and lake of before |  
|---|---|  
| after the tree's host was replaced, while the modules were made | run, and link programs |  
| by `kill -9`, when the new `lean` and its index were written beside it | run, and link programs |

Each wean has a host of its own, `lib/wean/host`. All is made in `data/lean/wean.next`, and the folder gets its name when it is whole. The programs find each other from their own place, so a package is a copy of the folder.  

## 4. The tests  

| | default | `--narrow` | minutes |  
|---|---|---|---|  
| `widths.sh`, new | 24 alike | 22 alike | 0.5, 0.3 |  
| `width.sh` | right, for both | | 0.5 |  
| `image.sh` | 21 alike | 21 alike | 0.4, 0.3 |  
| `plugin.sh` | 26 alike | 26 alike | 1.4, 1.3 |  
| `foreign.sh`, as main has it now | 20 alike | 20 alike | 0.8, 0.9 |  
| `certificates.sh` | one line | the same line | 4.2, 3.4 |  
| `command.sh` | 13 alike | 13 alike | 0.1, 0.1 |  
| `compare.sh test/backend/elab` | 14 alike | 14 alike | 0.3, 0.2 |  
| `compare.sh --every 20 lean/tests/elab lean/tests/compile` | 160 alike | 160 alike | 2.6, 2.0 |  
| `compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}` | 100 alike, 2 with-c, 6 left-out | the same | 14.9, 13.6 |  
| `probes/certificates/test/run.sh` | 65 ✓ | 65 ✓ | 12.1, 9.9 |  
| `packages.sh`, eight packages of others | 673 alike, 3 left-out | the same rows | 9.6, 6.1 with Lean's side made before |  

- `certificates.sh` lacks in both the signed index, which is on the Mac alone (`signedByWean`).  
- `elab/task_limit` counts tasks that sleep at the same time. Beside other work it said `false` in both widths, alone it is alike, twice in each.  
- No expected answer was changed. What changed in the tests: `--narrow` in the place of `--wide`, the folders of the widths, and in `image.sh` a link more in the wean that the test puts together.  
- `compare.sh --wide` still makes the programs of a test wide; of `lean` it says nothing.  

`scripts/wasm.sh kernel`, wean's checker, still a narrow program: `Init.Data.List.Basic` 4854 alike, 0 at `WORST`.  

## 5. Mathlib with the default `lean`  

A file with `import Mathlib`, a proof by `ring`, one by `exact?` and `#print axioms`; once each, and no measurement: the first run had to fetch 6 GB from a slow disk.  

| | s | answer |  
|---|---|---|  
| without an image | 251 | Lean's |  
| `lake env lean --write-image=Mathlib` | 34 | 8908 modules, 5820 MB |  
| with it | 43 | Lean's |  
| Lean | 76 | |  

## What did not go as designed  

1. **A library of the other width was linked anew and still said its old width**, so it was refused. `widths.sh` found it; the row now comes from the wean that links.  
2. `scripts/wasm.sh` must not be written over while it runs, for bash reads it as it goes. Put a new file in its place.  
3. A new host makes the seed's programs anew, and `runtime.sh` then takes all of wean's modules for old, which costs about ten minutes. It is right, only slow.  
4. This box's C library is 2.39, and `package` rightly refuses that. A copy of the script with that one number changed made the package here, as before; it was removed.  
5. The box was started anew once; the library and the checks of the certificates went on after it.  

## Open points  

- **To make a wide `lean` takes 12 GB**, and it is the default now. GitHub's Macs with Apple chips have 7 GB: whether `package.yml` gets through there is not tried, and no run of it was started from here. `width=narrow` needs 9 and went through there before.  
- `data/lean/wide` of a tree from before is no longer used and may be removed (about 4 GB). `data/lean/wean` there is narrow until `wasm.sh wean` has run.  
- Two weans of two widths that take turns at one package link its precompiled libraries anew each time. Who does that often gives each a copy.  
- The narrow runtime in the package holds the kernel, the backend and the certificates too, which no narrow program needs: 40 of the 70 MB could go.  
- Not tried: a Mac, ARM, `wasm.sh seed`, `publish`.  

**README.md**, proposed:  

- in the status, "one program holds at most 4 GB" becomes: "`lean` and programs that import it hold at most 16 GB, other programs 4 unless they are linked with `-m64`".  
- where packages are told of: "Programs have addresses of 32 bits, which is faster. One that needs more than 4 GB asks for 64 in its lakefile: `moreLinkArgs = [\"-m64\"]`. Lean's own lake reads that too."  

## The box  

`zstd` and `patchelf` came by `apt-get install`. The seed's 404 for Linux is as the note says.  
