# main: wean at the newest commit, tested and measured

Commit 72f8c6b, Lean 4.34.1, Mathlib v4.34.1 (d13f23b). Linux x86_64, 4 cores, 16 GB, 2027-01-01. No certificate of the library was checked anew, no program was changed.

**In short**: seven of the eight tests are right; `certificates.sh` fails only on its known case. wean's kernel gives Lean's verdict on all 215450 declarations of every 20th module. wean's lake takes over a Mathlib that Lean's lake built. The time lost on BitVec since c0310af is that of the addresses of 64 bits: with 32 today's wean needs 39.9 s, c0310af 40.4 on the same box, the default one 46.4.

## 1. Tests

| | exit | seconds | not right | right |
|---|---|---|---|---|
| `probes/certificates/test/run.sh` | 0 | 885 | none | 114 ✓ |
| `test/backend/compare.sh test/backend/elab` | 0 | 7 | none | `14 alike` |
| `test/backend/certificates.sh` | **1** | 251 | 1 case, known | the other cases say nothing, as they should |
| `test/backend/command.sh` | 0 | 3 | none | `13 alike` |
| `test/backend/foreign.sh` | 0 | 57 | none | `20 alike` |
| `test/backend/plugin.sh` | 0 | 84 | none | `26 alike` |
| `test/wap/test_hello.sh` | 0 | 326 | none | 9 ✓ |
| `test/backend/compare.sh --every 20 lean/tests/elab lean/tests/compile` | 0 | 46 | none | `160 alike`, of 160 |

The last ran alone. The others ran in four rows beside each other, so their seconds are longer than alone. The two comparisons were given `--results` with a file each.

All lines that are not right:

```
wrong: signedByWean
no signed index here: /home/user/wean/data/certificates/certificates-Init-Std-Lean-Lake.All-Batteries-Plausible-Qq-Cli-LeanSearchClient-Aesop-ImportGraph-ProofWidgets-1-of-1.index
```

- Known: `signedByWean` needs an index that only the Mac has.

## 2. Time and memory

The second of two runs, nothing else running. The peak is that of the largest process, in MB of 2^20 bytes. wean is the default one, with addresses of 64 bits.

| | wean: s, wall / user | MB | Lean: s, wall / user | MB | wall, wean to Lean |
|---|---|---|---|---|---|
| `lean lean/src/Init/Data/BitVec/Lemmas.lean` | 45.3 / 45.1 | 773 | 13.9 / 29.1 | 647 | 3.3 |
| a file with `import Lean` alone | 0.92 / 0.83 | 1780 | 0.73 / 0.52 | 1561 | 1.3 |
| `module`, `import Mathlib`, `--setup` with the public parts | 4.8 / 3.7 | 3198 | 2.6 / 2.2 | 2920 | 1.8 |
| `lake build` of a package that requires Mathlib | 12.2 / 10.0 | 3210 | 7.7 / 8.5 | 2932 | 1.6 |

The first runs, s wall, wean / Lean: 46.5 / 14.0; 1.00 / 0.79; 8.3 / 2.6; 25.3 / 8.9. The order was wean first, so its first runs of the last two read Mathlib from the disk, and Lean's found it in memory. wean's second run of BitVec has a run of the narrow wean between it and the first. All exits are 0, and none of the three `lean` cases says anything.

- `lake build`: the package of section 3 of import-mathlib.md, with the `lake-manifest.json` that Lean's lake made; its `.lake/build` was removed before each run. Both built `Importing` alone (`[8924/8925]`): in 5.5 s by wean, 2.9 s by Lean.
- The `.olean`, `.olean.server`, `.olean.private`, `.ir`, `.ir.sig` and `.ilean` of `Importing` are the same byte for byte. `Importing.c`, which is wean's note, its hash and the trace differ.
- `--setup` names the public `.olean` and the IR of the 8943 modules in Mathlib and its packages that have IR; the 18 modules of Mathlib's own program `cache` have none and are left out. The file is that of the package, with one theorem below the import.

## 3. What differs from the last report

The last one is of 2877723, on another box of the same description. Between the two lies one change of the program: 8c72772, the kernel computes operands however deep they lie within each other.

| | 2877723 | 72f8c6b |
|---|---|---|
| tests that are right | 7 of 8 | 7 of 8 |
| `run.sh` | 112 ✓, 991 s | 114 ✓, 885 s |
| BitVec, wean / Lean: s wall | 50.4 / 14.4 | 45.3 / 13.9 |
| … wean to Lean | 3.5 | 3.3 |
| … wean's peak, MB | 771 | 773 |
| `import Lean`, wean / Lean: s wall | 1.08 / 0.82 | 0.92 / 0.73 |
| … wean's peak, MB | 1778 | 1780 |
| `import Mathlib`, public parts, wean / Lean: s wall | 5.0 / 2.6 | 4.8 / 2.6 |
| … wean's peak, MB | 3193 | 3198 |
| `lake build`, wean / Lean: s wall | 13.5 / 8.1 | 12.2 / 7.7 |
| … wean's peak, MB | 3208 | 3210 |
| `lake build` without a manifest, Mathlib built by Lean | goes through, 39.7 s | goes through, 39.5 s |
| the kernel, every 20th module | not asked | 215450 alike, 0 at `WORST` |

- The times of wean are 4 to 15% lower, those of Lean 0 to 11%. Two boxes differ by as much, so this is no sign that the program became faster. The peaks are the same.
- The two more ✓ of `run.sh` came with 8c72772.

## 4. A Mathlib that Lean's lake built

**It goes through**: exit 0, 39.5 s wall, 27.7 s user, peak 3210 MB. The package lay in a new folder without `.lake` and without `lake-manifest.json`; `MATHLIB_NO_CACHE_ON_UPDATE` was not set. Mathlib was a copy (`cp -a`) made before wean touched the original, with Lean's `cache` and Lean's C in `.lake/build/ir/Cache`.

| | |
|---|---|
| does it take Mathlib over? | yes: what it wrote there are the files of `cache`, one note of Batteries that `cache` needs (`OpenPrivate.c.o.export`), and files with hashes; no `.olean`, `.ir` or `.c` |
| does it build `cache`? | yes, 19 notes (`.c.o.export`) in 0.15 to 0.20 s each, then `cache:exe` in 3.1 s; the program is wean's, 3.1 MB |
| does the hook run it? | yes, `cache get` finds all 8908 files there |
| the manifest | that of Lean's lake but for the two folder names, which differ by where the package lies |
| the files of `Importing` | the module files are those that wean made in section 2, byte for byte; `Importing.c` with its hash, the setup file and the trace differ |

Its output, shortened by 18 lines like the one that is shown for `Cache.Cli`:

```
info: importing: no previous manifest, creating one from scratch
info: toolchain not updated; already up-to-date
info: mathlib: running post-update hooks
✔ [11/41] Built Cache.Cli:c.o (181ms)
✔ [41/41] Built cache:exe (3.1s)
Current branch: HEAD
Using cache from origin: (some leanprover-community/mathlib4)
No files to download
Already decompressed 8908 file(s)
✔ [8924/8925] Built Importing (9.6s)
Build completed successfully (8925 jobs).
```

Not tried: whether wean's `cache` also fetches and unpacks, as nothing was missing here.

## 5. The kernel against Lean's

`test_compare.sh`: every line ✓. `Init.Data.List.Basic` with all it stands on: `alike: 4854 declarations, 1 files`, 0 at `WORST`.

Every 20th of the 2356 modules of Init, Std and Lean, from the first on: 118 modules, 33 of Init, 24 of Std, 61 of Lean, three at a time. Exit 0, 56 s. The summary:

```
WORST: wean accepts, Lean does not: 0
alike: 215450 declarations, 118 files
```

**No verdict differs**, no run failed and wean gave up nowhere. Each module holds the theorems of others as axioms (`alone.sh`), so a theorem is checked only in the module that proves it. A declaration that several modules need is counted in each. The files are right ones, without mutants: they say little of whether wean refuses what it must.

## 6. Is the time lost since c0310af that of the addresses of 64 bits?

**Yes, all of it that can be measured.** c0310af was built on this box too, in a clone of its own. With addresses of 32 bits the wean of today is as fast as that one.

`lean lean/src/Init/Data/BitVec/Lemmas.lean`, s wall / peak MB, in turn, nothing beside them, the same source for all. All exits are 0, none says anything. `#eval System.Platform.target` says `wasm64` of the default one and `wasm32` of the two others.

| run | c0310af, 32 bits | today, `--narrow`, 32 bits | today, default, 64 bits |
|---|---|---|---|
| first row, 1 | | 36.7 / 636 | 46.5 / 773 |
| 2 | | 36.7 / 637 | 45.3 / 773 |
| 3 | | 37.6 / 636 | 46.2 / 773 |
| second row, 45 minutes later, 1 | 40.8 / 633 | 42.5 / 538 | 49.6 / 725 |
| 2 | 40.4 / 633 | 38.3 / 542 | 45.0 / 728 |
| 3 | 38.1 / 633 | 39.9 / 542 | 46.4 / 728 |
| second row, middle | **40.4** | **39.9** | **46.4** |
| second row, lowest | 38.1 | 38.3 | 45.0 |

- **32 bits, c0310af to today**: 0.99 by the middle, 1.01 by the lowest. The runs of one wean differ by up to 11% in the second row, so a loss of a few hundredths by another commit would not be seen.
- **32 to 64 bits, today**: 1.16 by the middle and 1.17 by the lowest of the second row, 1.26 and 1.23 of the first. notes/address-width.md has 1.21.
- **Why the last report had 1.4** (35.6 s to 50.4): its box was slower, Lean needed 14.4 s there instead of 13.0. Set against Lean it was 1.28.
- **Memory**: the peak of one and the same wean went down between the rows, by 95 MB with 32 bits and by 45 with 64. Nothing of it was made anew in between; why was not looked into. In either row 64 bits take more: 1.21 and 1.34 times.

## 7. Faults

None was found beside the known line.

## What did not work as written

- `zstd` was missing: `apt-get install zstd`.
- `library.sh` fetches and certifies at once, so its commands for fetching were run by hand. cache.mathlib.org is allowed.
- The manifest for section 2 was made by Lean's `lake update` with `MATHLIB_NO_CACHE_ON_UPDATE=1`.
- `wasm.sh lake` had nothing to do: `wasm.sh wean` makes lake too.
- The first runs with `--setup` were mine to repeat: the setup file lacked `dynlibs`, `plugins` and `options`, which both `lean` refuse in the same words. Section 2 has the runs with the whole file.
- The box's checkout is shallow, so a clone of it lacks c0310af; it was fetched into the clone by its full hash.
- A first state of this report, without c0310af in section 6, was pushed as 3343260.

## The box

4 cores, 16 GB, 60 GB of free disk at the start, 24 at the end; 74 minutes in all.

| step | minutes | MB of disk |
|---|---|---|
| wap's toolchain | 0.2 | 1522 |
| zstd | 0.2 | 57 |
| seed | 0.4 | 72 |
| Lean | 0.2 | 2970 |
| Lean's source | 0.9 | 777 |
| wasmtime | under 0.1 | 100 |
| Mathlib's source | 0.1 | 291 * |
| Mathlib's built files, `lake exe cache get` | 1.2 | 7631 * |
| the packages | 0.3 | 40 * |
| the copy of Mathlib for section 4 | 0.4 | 7374 * |
| `wasm.sh wean` | 16.2 | about 5700 * |
| `wasm.sh lake` | 0 | 0 |
| the four sanity checks: `2`, then `1 alike` three times | 0.2 | 21 |
| `wasm.sh wean --narrow` | 4.0 | 2492 |
| section 2 and the first row of section 6 | 5.9 | 14 |
| section 4 | 0.7 | not measured |
| `run.sh` | 14.8 | 1778 ** |
| `test_hello.sh` | 5.4 | 1365 ** |
| `certificates.sh` | 4.2 | 1166 ** |
| `plugin.sh` | 1.4 | 498 ** |
| `foreign.sh` | 1.0 | 622 ** |
| `command.sh`, `elab` | 0.2 | 9 ** |
| every 20th test | 0.8 | 2 |
| section 5: `test_compare.sh`, `List.Basic` | 0.4 | 478 |
| section 5: the export of 118 modules | 0.5 | 719 |
| section 5: the comparison | 0.9 | 8 |
| section 6: c0310af built | 15.2 | 5116 |
| section 6: the second row | 6.6 | 0 |

\* Mathlib was fetched and copied while `wasm.sh wean` ran; for that one what was measured, less Mathlib's and the copy's.
\** These ran beside each other, so what is given for one holds part of the others'.
