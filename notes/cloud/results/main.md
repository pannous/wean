# main: wean at the newest commit, tested and measured

Commit c0310af, Lean 4.34.1, Mathlib v4.34.1 (d13f23b). Linux x86_64, 4 cores, 16 GB, 2026-12-26. No certificate of the library was checked anew, no program was changed.

**In short**: six of the eight tests are right; the other two fail only on the two known lines. wean's lake now takes over a Mathlib that Lean's lake built: without a manifest it builds `cache` and goes through. No new fault was found.

## 1. Tests

| | exit | seconds | not right | right |
|---|---|---|---|---|
| `probes/certificates/test/run.sh` | 0 | 486 | none | 65 ✓ |
| `test/backend/compare.sh test/backend/elab` | 0 | 6 | none | `14 alike` |
| `test/backend/certificates.sh` | **1** | 194 | 1 case of 29, known | the other cases say nothing, as they should |
| `test/backend/command.sh` | 0 | 2 | none | `13 alike` |
| `test/backend/foreign.sh` | **1** | 53 | 1 line, known | all else, with the three new checks of a package that Lean built before |
| `test/backend/plugin.sh` | 0 | 74 | none | `26 alike` |
| `test/wap/test_hello.sh` | 0 | 299 | none | 9 ✓ |
| `test/backend/compare.sh --every 20 lean/tests/elab lean/tests/compile` | 0 | 40 | none | `160 alike`, of 160 |

The last ran alone. The others ran in four rows beside each other, so their seconds are longer than alone. The two comparisons were given `--results` with a file each, else they write the same one.

All lines that are not right:

```
wrong: signedByWean
no signed index here: /home/user/wean/data/certificates/certificates-Init-Std-Lean-Lake.All-Batteries-Plausible-Qq-Cli-LeanSearchClient-Aesop-ImportGraph-ProofWidgets-1-of-1.index
```
```
differs: a program that this host cannot run
1c1
< Error: this host cannot run /home/user/wean/data/lean/programs/foreign/wean/.lake/build/bin/importing: failed deserialization
---
> 
```

- Known: `signedByWean` needs an index that only the Mac has.
- Known: `foreign.sh` asks for wasmtime's words "failed deserialization", which Linux says otherwise.

## 2. Time and memory

The second of two runs, nothing else running. The peak is that of the largest process, in MB of 2^20 bytes.

| | wean: s, wall / user | MB | Lean: s, wall / user | MB | wall, wean to Lean |
|---|---|---|---|---|---|
| `lean lean/src/Init/Data/BitVec/Lemmas.lean` | 35.6 / 35.4 | 631 | 13.0 / 27.3 | 657 | 2.7 |
| a file with `import Lean` alone | 0.86 / 0.79 | 1440 | 0.73 / 0.51 | 1560 | 1.2 |
| `module`, `import Mathlib`, `--setup` with the public parts | 4.5 / 3.7 | 2428 | 2.4 / 2.0 | 2915 | 1.9 |
| `lake build` of a package that requires Mathlib | 13.8 / 11.9 | 2449 | 7.8 / 8.3 | 2932 | 1.8 |

The first runs, s wall, wean / Lean: 37.2 / 13.1; 0.72 / 0.76; 7.0 / 2.5; 19.7 / 8.1. All exits are 0, and none of the three `lean` cases says anything.

- `lake build`: the package of section 3 of import-mathlib.md, with the `lake-manifest.json` that Lean's lake made; its `.lake/build` was removed before each run. Both built `Importing` alone (`[8924/8925]`): in 5.4 s by wean, 2.7 s by Lean. Of Mathlib and its packages no module file, IR or C was written.
- The `.olean`, `.olean.server`, `.olean.private`, `.ir`, `.ir.sig` and `.ilean` of `Importing` are the same byte for byte. `Importing.c`, which is wean's note, and the trace differ.
- `--setup` names the public `.olean` and the IR of 8961 modules, all that lie in Mathlib and its packages.

## 3. What differs from the last report

The last one is of aed1604, on another box of the same description, so small differences mean nothing.

| | aed1604 | c0310af |
|---|---|---|
| tests that are right | 6 of 8 | 6 of 8, the same two lines |
| `foreign.sh` | | three checks more, of 853678c, all right |
| BitVec, wean / Lean: s wall | 40.9 / 14.8 | 35.6 / 13.0 |
| `import Lean`, wean / Lean | 0.79 / 0.71 | 0.86 / 0.73 |
| `import Mathlib`, public parts, wean / Lean | 4.7 / 2.8 | 4.5 / 2.4 |
| `lake build`, wean / Lean | 16.1 / 8.5 | 13.8 / 7.8 |
| `lake build` without a manifest, Mathlib built by Lean | not tried; failed at 4c2f3f3 | goes through |

Lean itself was faster here by 8 to 14% but for `import Lean`, so the lower seconds of wean are most likely the box's.

## 4. A Mathlib that Lean's lake built

**It goes through**: exit 0, 31.0 s wall, 23.9 s user, peak 2446 MB. The package lay in a new folder without `.lake` and without `lake-manifest.json`; `MATHLIB_NO_CACHE_ON_UPDATE` was not set. Mathlib was a copy (`cp -a`) made before wean touched the original, with Lean's `cache` (123 MB) and Lean's C in `.lake/build/ir/Cache`.

| | |
|---|---|
| does it take Mathlib over? | yes, it built none of its modules, only `Importing` |
| does it build `cache`? | yes, 19 notes in the place of Lean's C, 0.12 to 0.17 s each, then `cache:exe` in 2.5 s; the program is wean's, 2.7 MB |
| does the hook run it? | yes, `cache get` finds all 8908 files there |
| the manifest | that of Lean's lake but for the two folder names, which differ by where the package lies |
| the files of `Importing` | as Lean's, byte for byte, but for the trace |

Its output, shortened by 18 lines like the two that are shown:

```
info: importing: no previous manifest, creating one from scratch
info: toolchain not updated; already up-to-date
info: mathlib: running post-update hooks
✔ [11/41] Built Cache.Cli:c.o (156ms)
✔ [41/41] Built cache:exe (2.5s)
Current branch: HEAD
Using cache from origin: (some leanprover-community/mathlib4)
No files to download
Already decompressed 8908 file(s)
✔ [8924/8925] Built Importing (7.3s)
Build completed successfully (8925 jobs).
```

Not tried: whether wean's `cache` also fetches and unpacks, as nothing was missing here. Lean's lake was not run on the same copy.

## 5. Faults

None beside the two known lines.

## What did not work as written

- `zstd` was missing: `apt-get install zstd`.
- `library.sh` fetches and certifies at once, so its commands for fetching were run by hand, unchanged. cache.mathlib.org is allowed.
- The manifest for section 2 was made by Lean's `lake update` with `MATHLIB_NO_CACHE_ON_UPDATE=1`.

## The box

4 cores, 16 GB, 60 GB of free disk at the start, 34 at the end; about 30 minutes in all.

| step | minutes | MB of disk |
|---|---|---|
| zstd | 0.1 | 58 |
| wap's toolchain | 0.2 | 1521 |
| seed | 0.4 | 73 |
| Lean | 0.2 | 2970 |
| Lean's source | 0.9 | 777 * |
| wasmtime | under 0.1 | 100 * |
| `wasm.sh wean` | 14.1 | about 3600 * |
| `wasm.sh lake` | 0.3 | 37 |
| the four sanity checks: `2`, then `1 alike` three times | 0.1 | 21 |
| Mathlib's source | 0.1 | 179 ** |
| Mathlib's built files, `lake exe cache get` | 1.3 | about 7200 * |
| the packages | 0.3 | 40 ** |
| the copy of Mathlib for section 4 | 0.5 | 7374 * |
| section 2, all runs | 2.8 | 13 |
| section 4 | 0.5 | 111 less, as Lean's `cache` is replaced |
| `run.sh` | 8.1 | 1588 *** |
| `test_hello.sh` | 5.0 | 1305 *** |
| `certificates.sh` | 3.2 | 1150 *** |
| `plugin.sh` | 1.2 | 498 *** |
| `foreign.sh` | 0.9 | 628 *** |
| `command.sh`, `elab` | 0.1 | under 1 *** |
| every 20th test | 0.7 | 2 |

\* Steps that ran beside each other: their own folders by `du`; for `wasm.sh wean` what was measured, less Mathlib's and the copy's.
\** Measured by `df` while other steps ran, so it may hold part of theirs.
\*** These ran beside each other, so what is given for one holds part of the others'.
