# main: wean at the newest commit, tested and measured

Commit 2877723, Lean 4.34.1, Mathlib v4.34.1 (d13f23b). Linux x86_64, 4 cores at 2.1 GHz, 16 GB, 2027-01-01. No certificate of the library was checked anew, no program was changed.

**In short**: seven of the eight tests are right; `certificates.sh` fails only on its known case. wean's lake takes over a Mathlib that Lean's lake built. wean needs more time and memory than at c0310af, on BitVec 50.4 s instead of 35.6; most of that fits the addresses of 64 bits that came in between, which was not checked here.

## 1. Tests

| | exit | seconds | not right | right |
|---|---|---|---|---|
| `probes/certificates/test/run.sh` | 0 | 991 | none | 112 ✓ |
| `test/backend/compare.sh test/backend/elab` | 0 | 7 | none | `14 alike` |
| `test/backend/certificates.sh` | **1** | 283 | 1 case, known | the other cases say nothing, as they should |
| `test/backend/command.sh` | 0 | 2 | none | `13 alike` |
| `test/backend/foreign.sh` | 0 | 55 | none | `20 alike` |
| `test/backend/plugin.sh` | 0 | 93 | none | `26 alike` |
| `test/wap/test_hello.sh` | 0 | 357 | none | 9 ✓ |
| `test/backend/compare.sh --every 20 lean/tests/elab lean/tests/compile` | 0 | 52 | none | `160 alike`, of 160 |

The last ran alone. The others ran in four rows beside each other, so their seconds are longer than alone. The two comparisons were given `--results` with a file each.

All lines that are not right:

```
wrong: signedByWean
no signed index here: /home/user/wean/data/certificates/certificates-Init-Std-Lean-Lake.All-Batteries-Plausible-Qq-Cli-LeanSearchClient-Aesop-ImportGraph-ProofWidgets-1-of-1.index
```

- Known: `signedByWean` needs an index that only the Mac has.

## 2. Time and memory

The second of two runs, nothing else running. The peak is that of the largest process, in MB of 2^20 bytes. `lean` and `lake` of wean are those with addresses of 64 bits, the default.

| | wean: s, wall / user | MB | Lean: s, wall / user | MB | wall, wean to Lean |
|---|---|---|---|---|---|
| `lean lean/src/Init/Data/BitVec/Lemmas.lean` | 50.4 / 50.3 | 771 | 14.4 / 29.5 | 650 | 3.5 |
| a file with `import Lean` alone | 1.08 / 0.92 | 1778 | 0.82 / 0.61 | 1561 | 1.3 |
| `module`, `import Mathlib`, `--setup` with the public parts | 5.0 / 4.0 | 3193 | 2.6 / 2.2 | 2893 | 1.9 |
| `lake build` of a package that requires Mathlib | 13.5 / 11.4 | 3208 | 8.1 / 8.6 | 2906 | 1.7 |

The first runs, s wall, wean / Lean: 51.2 / 16.0; 1.31 / 0.87; 5.2 / 5.5; 16.0 / 8.7. A third run of BitVec, about half an hour later: 56.8 / 14.7. All exits are 0, and none of the three `lean` cases says anything.

- `lake build`: the package of section 3 of import-mathlib.md, with the `lake-manifest.json` that Lean's lake made; its `.lake/build` was removed before each run. Both built `Importing` alone (`[8924/8925]`): in 5.9 s by wean, 3.0 s by Lean. No file of Mathlib or its packages was written.
- The `.olean`, `.olean.server`, `.olean.private`, `.ir`, `.ir.sig` and `.ilean` of `Importing` are the same byte for byte. `Importing.c`, which is wean's note, its hash and the trace differ.
- `--setup` names the public `.olean` and the IR of the 8943 modules in Mathlib and its packages that have IR; the modules of Mathlib's own program `cache` have none and are left out.

## 3. What differs from the last report

The last one is of c0310af, on another box of the same description, so small differences mean nothing. Lean itself was 4 to 12% slower on this box.

| | c0310af | 2877723 |
|---|---|---|
| tests that are right | 6 of 8 | 7 of 8 |
| `foreign.sh` | 1 line wrong, known | right: 5006a0e takes any words of wasmtime |
| `run.sh` | 65 ✓, 486 s | 112 ✓, 991 s |
| BitVec, wean / Lean: s wall | 35.6 / 13.0 | **50.4** / 14.4 |
| … wean to Lean | 2.7 | **3.5** |
| … wean's peak, MB | 631 | 771 |
| `import Lean`, wean / Lean: s wall | 0.86 / 0.73 | 1.08 / 0.82 |
| … wean's peak, MB | 1440 | 1778 |
| `import Mathlib`, public parts, wean / Lean: s wall | 4.5 / 2.4 | 5.0 / 2.6 |
| … wean's peak, MB | 2428 | 3193 |
| `lake build`, wean / Lean: s wall | 13.8 / 7.8 | 13.5 / 8.1 |
| … wean's peak, MB | 2449 | 3208 |
| `lake build` without a manifest, Mathlib built by Lean | goes through, 31.0 s | goes through, 39.7 s |

- **BitVec**: against Lean on the same box wean is 1.28 times slower than at c0310af. notes/address-width.md gives 1.21 in time and 1.32 in memory for addresses of 64 bits on this same file, so they are the likely reason for most of it (b651cea made them the default). No wean with `--narrow` was made here to tell, so a smaller loss from another commit is not excluded.
- **Memory**: the peaks grew by 22 to 32%, which fits that note as well.

## 4. A Mathlib that Lean's lake built

**It goes through**: exit 0, 39.7 s wall, 30.0 s user, peak 3208 MB. The package lay in a new folder without `.lake` and without `lake-manifest.json`; `MATHLIB_NO_CACHE_ON_UPDATE` was not set. Mathlib was a copy (`cp -a`) made before wean touched the original, with Lean's `cache` (123 MB) and Lean's C in `.lake/build/ir/Cache`.

| | |
|---|---|
| does it take Mathlib over? | yes, no `.olean`, `.ir` or `.c` of it was written; it built only `Importing` |
| does it build `cache`? | yes, 19 notes (`.c.o.export`) in 0.15 to 0.21 s each, then `cache:exe` in 3.6 s; the program is wean's, 3.1 MB. Lean's C stays beside them |
| does the hook run it? | yes, `cache get` finds all 8908 files there |
| the manifest | that of Lean's lake but for the two folder names, which differ by where the package lies |
| the files of `Importing` | the module files are as Lean's, byte for byte; `Importing.c` with its hash, the setup file and the trace differ |

Its output, shortened by 18 lines like the one that is shown for `Cache.Cli`:

```
info: importing: no previous manifest, creating one from scratch
info: toolchain not updated; already up-to-date
info: mathlib: running post-update hooks
✔ [11/41] Built Cache.Cli:c.o (212ms)
✔ [41/41] Built cache:exe (3.6s)
Current branch: HEAD
Using cache from origin: (some leanprover-community/mathlib4)
No files to download
Already decompressed 8908 file(s)
✔ [8924/8925] Built Importing (8.2s)
Build completed successfully (8925 jobs).
```

Not tried: whether wean's `cache` also fetches and unpacks, as nothing was missing here.

## 5. Faults

No wrong answer was found beside the known line. The slower BitVec of section 3 is the one thing to look at; its smallest example is `lean lean/src/Init/Data/BitVec/Lemmas.lean` by a wean made with `--narrow` and by the default one.

## What did not work as written

- `zstd` was missing: `apt-get install zstd`.
- `library.sh` fetches and certifies at once, so its commands for fetching were run by hand. cache.mathlib.org is allowed.
- The manifest for section 2 was made by Lean's `lake update` with `MATHLIB_NO_CACHE_ON_UPDATE=1`.
- `wasm.sh lake` had nothing to do: `wasm.sh wean` makes lake too.

## The box

4 cores, 16 GB, 60 GB of free disk at the start, 33 at the end; about 55 minutes in all.

| step | minutes | MB of disk |
|---|---|---|
| wap's toolchain | 0.3 | 1521 |
| zstd | 0.1 | 220 ** |
| seed | 0.4 | 68 * |
| Lean | 0.4 | 2970 * |
| Lean's source | 0.9 | 777 * |
| wasmtime | 0.1 | 100 * |
| Mathlib's source | 0.2 | 442 ** |
| `wasm.sh wean` | 19.1 | about 5500 *** |
| Mathlib's built files, `lake exe cache get` | 1.3 | about 7200 *** |
| the packages | 0.3 | 40 *** |
| the copy of Mathlib for section 4 | 0.5 | 7374 *** |
| `wasm.sh lake` | 0 | 0 |
| the four sanity checks: `2`, then `1 alike` three times | 0.2 | 21 |
| section 2, all runs but the third of BitVec | 3.4 | 14 |
| section 4 | 0.7 | 110 less, as Lean's `cache` is replaced |
| `run.sh` | 16.5 | 1777 **** |
| `test_hello.sh` | 6.0 | 1329 **** |
| `certificates.sh` | 4.7 | 1165 **** |
| `plugin.sh` | 1.6 | 498 **** |
| `foreign.sh` | 0.9 | 629 **** |
| `command.sh`, `elab` | 0.2 | 2 **** |
| every 20th test | 0.9 | 3 |

\* Ran beside each other: their own folders by `du`.
\** Measured by `df` while other steps ran, so it holds part of theirs.
\*** Mathlib was fetched and copied while `wasm.sh wean` ran; for that one what was measured, less Mathlib's and the copy's.
\**** These ran beside each other, so what is given for one holds part of the others'.
