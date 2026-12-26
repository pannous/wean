# main: wean at the newest commit, tested and measured

Commit aed1604, Lean 4.34.1, Mathlib v4.34.1 (d13f23b). Linux x86_64, 4 cores at 2.1 GHz, 16 GB, 2026-12-26. No certificate of the library was checked anew, no program was changed.

**In short**: six of the eight tests are right. `foreign.sh` fails on the words of one message, `certificates.sh` on one case whose signed index is not on this box. Neither shows a wrong answer of wean. `import Mathlib` by its public parts takes wean 4.7 s, Lean 2.8 s.

## 1. Tests

| | exit | seconds | not right | right |
|---|---|---|---|---|
| `probes/certificates/test/run.sh` | 0 | 560 | none | 65 ✓ |
| `test/backend/compare.sh test/backend/elab` | 0 | 7 | none | `14 alike` |
| `test/backend/certificates.sh` | **1** | 214 | 1 case of 29, below | the other cases say nothing, as they should |
| `test/backend/command.sh` | 0 | 1 | none | `13 alike` |
| `test/backend/foreign.sh` | **1** | 48 | 1 line, below | all else |
| `test/backend/plugin.sh` | 0 | 81 | none | `26 alike` |
| `test/wap/test_hello.sh` | 0 | 306 | none | 9 ✓ |
| `test/backend/compare.sh --every 20 lean/tests/elab lean/tests/compile` | 0 | 43 | none | `160 alike`, of 160, none left out |

The last ran alone, the others beside each other, so their seconds are longer than alone. The two comparisons were given `--results` with a file each, else they write the same one.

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

## 2. Time and memory

The second of two runs. The peak is that of the largest process, in MB of 2^20 bytes.

| | wean: s, wall / user | MB | Lean: s, wall / user | MB | wall, wean to Lean |
|---|---|---|---|---|---|
| `lean lean/src/Init/Data/BitVec/Lemmas.lean` | 40.9 / 40.7 | 631 | 14.8 / 29.5 | 649 | 2.8 |
| a file with `import Lean` alone | 0.79 / 0.70 | 1440 | 0.71 / 0.49 | 1564 | 1.1 |
| `module`, `import Mathlib`, `--setup` with the public parts | 4.7 / 3.9 | 2430 | 2.8 / 2.4 | 2920 | 1.7 |
| `lake build` of a package that requires Mathlib | 16.1 / 14.1 | 2450 | 8.5 / 9.4 | 2933 | 1.9 |

The first runs, s wall, wean / Lean: 44.1 / 15.9; 0.93 / 0.93; 4.7 / 2.4; 22.7 / 9.5. All exits are 0, and none of the three `lean` cases says anything.

- Lean spreads BitVec over several cores, wean uses one: by user time wean takes 1.4 times as long, by the clock 2.8.
- The `lake build` is the package of section 3 of import-mathlib.md with the `lake-manifest.json` that Lean's lake made; `.lake/build` was removed before each run. Both built `Importing` alone (`[8924/8925]`), nothing of Mathlib: in 7.3 s by wean, 3.3 s by Lean. `Importing.olean`, `.olean.server`, `.olean.private`, `.ir`, `.ir.sig` and `.ilean` are the same byte for byte.
- `--setup` names the public `.olean`, `.ir.sig` and `.ir` of 8961 modules, all that lie in Mathlib and its packages.

## 3. What differs from the last report

There is none of this job. Beside notes/cloud/results/import-mathlib.md (commit 4c2f3f3, a box of the same description, but another one, so small differences mean nothing):

| | 4c2f3f3 | 4c2f3f3 with its patch | here |
|---|---|---|---|
| `import Mathlib`, public parts, wean: s, wall / user | 131.1 / 129.2 | 5.4 / 4.3 | 4.7 / 3.9 |
| `lake build`, wean: s, wall / user | 136.8 / 134.0 | 14.4 / 11.8 | 16.1 / 14.1 |
| `elab` | 13 alike | 13 alike | 14 alike, `region_size` is new |
| `foreign.sh` | the same line | the same line | the same line |

- 2608f50 has the gain that was proposed there.
- `CompactedRegion.size`, wrong there, is tested by `region_size` and alike now.
- The failure of wean's lake without a manifest was not tried again.

## 4. The faults

1. **`foreign.sh` expects words of wasmtime that it does not say here**, perhaps those it says on the Mac (a guess, not tried). The program is refused as it should be, with exit 134, in other words than the test greps for. A linked program cut after 1000, 50000 or 100000 bytes gives the same each time:

   ```
   Error: this host cannot run …/bin/importing: failed to parse section headers

   Caused by:
       Invalid ELF section header offset/size/alignment
   ```
   To see it: `head -c 1000 importing >cut && cat cut >importing`, with `Importing.olean` moved away as the test does, else the program is linked anew. The fault is in the expectation. What the test could ask for instead is `Error: this host cannot run <file>: ` and the exit.
2. **`certificates.sh signedByWean` needs a file that no checkout has**: the index signed with wean's private key, in `data/`. It is not compared here, so the case says nothing about wean. To see it: `bash test/backend/certificates.sh signedByWean` in a fresh checkout. compare.md does not say how a box gets the index.

## What did not work as written

- `zstd` was missing: `apt-get install zstd`.
- The seed's archive for Linux gives 404, as compare.md says; the native wap was built here.
- `library.sh` fetches and certifies at once, so its commands for fetching were run by hand, unchanged. cache.mathlib.org is allowed.
- A `--setup` file must name `dynlibs`, `plugins` and `options` too, or both wean and Lean refuse it with the same words (`Lean.ModuleSetup.dynlibs: expected JSON array, got 'null'`). The first two rounds of that case failed for this, by a fault of my file, and were run again.
- The manifest was made by Lean's `lake update` with `MATHLIB_NO_CACHE_ON_UPDATE=1`.

## The box

4 cores, 16 GB, 60 GB of free disk at the start, 41 at the end; 35 minutes in all.

| step | minutes | MB of disk |
|---|---|---|
| zstd | 0.1 | 58 |
| wap's toolchain | 0.4 | 1521 |
| seed | 0.4 | 72 |
| Lean | 0.2 | 2970 |
| Lean's source | 0.9 | 777 |
| wasmtime | under 0.1 | 100 |
| `wasm.sh wean` | 16.7 | about 4700 * |
| `wasm.sh lake` | 0.3 | 37 |
| the four sanity checks: `2`, then `1 alike` three times | 0.2 | 21 |
| Mathlib's source | 0.1 | 415 * |
| Mathlib's built files, `lake exe cache get` | 1.3 | 7631 * |
| the packages | 0.3 | 40 * |
| `run.sh` | 9.3 | 1583 ** |
| `test_hello.sh` | 5.1 | 1262 ** |
| `certificates.sh` | 3.6 | 77 ** |
| `plugin.sh` | 1.4 | 1088 ** |
| `foreign.sh` | 0.8 | 1081 ** |
| `command.sh`, `elab` | 0.1 | 3 ** |
| every 20th test | 0.7 | 2 |
| section 2, all runs | 3.3 | under 20 |

\* Mathlib was fetched while `wasm.sh wean` ran; the 12775 MB measured during that step have Mathlib's 8086 taken off.
\** These ran beside each other, so what is given for one holds part of the others'.
