# bare-mathlib: Mathlib without its proofs, in Lean and in wean

Commit 3abd344, Lean 4.34.1, Mathlib v4.34.1 (d13f23b), index `certificates-4.34.1.index` (69201360 bytes, sha256 3f405e0e3b7d…, `verify`: signed by wean, with its private key). Linux x86_64, 4 cores at 2.1 GHz, 16 GB, 2026-12-25. No certificate was checked anew.

**The main question**: a plain file with `import Mathlib` does not run in wean within its 4 GB of addresses, neither with proofs nor without. The thin copy gets much further, but not to the end. The same import does run in wean, with proofs too, in a file that begins with `module` when `--setup` names only the public part of each module.

| `import Mathlib` in wean | with proofs | thin copy |
|---|---|---|
| plain file | fails, exit 134 | fails, exit 134 |
| `module` file, found by `LEAN_PATH` | fails, exit 134 | fails, exit 134 |
| `module` file, public parts by `--setup` | runs, 77 s, 2334 MB | runs, 76 s, 2311 MB |

## 1. The thin copy

`certificates bare data/bare-mathlib --certificates <index> --of Mathlib Mathlib`, by the program Lean's lake built:

| | |
|---|---|
| exit | 0 |
| seconds | 358 (339.7 user, 11.7 system) |
| peak of memory, the largest process | 1416 MB |
| proofs | 449598 |
| replaced by a certificate | 358579 (79.8%), all signed by wean |
| kept, as the kernel may compute with them | 91019 (20.2%) |
| kept, as they have no certificate | 0 |

Counted again in the files written, by another script: 358579 and 91019. What the kept ones end in, the most frequent:

| | | | |
|---|---|---|---|
| `Iff` | 36642 | `CategoryTheory.IsIso` | 977 |
| `Continuous` | 2411 | `ContinuousConstSMul` | 527 |
| `SMulCommClass` | 2385 | `ContinuousAdd` | 526 |
| `And` | 1910 | `Function.Bijective` | 515 |
| `IsScalarTower` | 1748 | `Nat.AtLeastTwo` | 511 |

Sizes of Mathlib's own 8530 modules, MB of 10^6 bytes:

| | with proofs | thin | |
|---|---|---|---|
| `.olean` | 1851 | 1821 | -2% |
| `.olean.server` | 104 | 104 | 0 |
| `.olean.private` | 3650 | 1661 | -54% |
| all | 5605 | 3587 | -36% |

The 18 modules `Cache.*` (8 MB), which lie in the same folder, are not counted. With the packages, what `import Mathlib` reads beside Lean's library is 8908 modules, 5815 MB, thin 3797 MB.

The packages were not linked. They have roots of their own, so their folders simply stand behind the copy in the path:

```bash
LEAN_PATH=data/bare-mathlib:<mathlib>/.lake/packages/{Cli,batteries,Qq,aesop,proofwidgets,importGraph,LeanSearchClient,plausible}/.lake/build/lib/lean   # one entry each, by :
```

With proofs, `<mathlib>/.lake/build/lib/lean` stands in the first place.

## 2. The imports

Seconds: with the disk's cache dropped / the lower of two runs after it. Peak resident memory: the highest of the three. All three runs of a case ended alike.

| import | MB of module files, with proofs / thin | who | with proofs: s | MB | exit | thin: s | MB | exit |
|---|---|---|---|---|---|---|---|---|
| `Mathlib.Analysis.Calculus.Deriv.Basic` | 1269 / 1037 | Lean | 4.5 / 1.5 | 2366 | 0 | 4.2 / 1.5 | 2184 | 0 |
| | | wean | 13.9 / 9.8 | 2081 | 0 | 12.1 / 9.5 | 1925 | 0 |
| `Mathlib.Tactic` | 2186 / 1667 | Lean | 6.2 / 1.7 | 3229 | 0 | 5.5 / 1.8 | 2808 | 0 |
| | | wean | 21.8 / 19.9 | 2822 | 0 | 19.3 / 15.8 | 2451 | 0 |
| `Mathlib.NumberTheory.LSeries.RiemannZeta` | 2233 / 1624 | Lean | 6.3 / 1.6 | 3259 | 0 | 6.1 / 1.8 | 2772 | 0 |
| | | wean | 26.2 / 19.8 | 2829 | 0 | 23.7 / 18.8 | 2395 | 0 |
| `Mathlib` | 5815 / 3797 | Lean | 15.9 / 3.6 | 6476 | 0 | 11.4 / 3.8 | 5063 | 0 |
| | | wean | 13.8 / 8.1 | 3057 | **134** | 15.6 / 7.5 | 3055 | **134** |
| `Mathlib.NumberTheory.LSeries.PrimesInAP` | 2665 / 1915 | Lean | 7.7 / 2.1 | 3673 | 0 | 6.5 / 2.2 | 3078 | 0 |
| | | wean | 30.8 / 25.1 | 3167 | 0 | 34.1 / 23.8 | 2632 | 0 |
| `Mathlib`, file begins with `module` | see 2.2 | Lean | 7.9 / 2.7 | 3316 | 0 | 9.0 / 2.8 | 3272 | 0 |
| | | wean | 13.1 / 7.5 | 3019 | **134** | 13.7 / 7.2 | 3020 | **134** |
| the same with `--setup`, public parts | 1914 with proofs, the public `.olean` alone, `.ir` not counted | Lean | 6.7 / 2.7 | 2827 | 0 | 6.7 / 2.7 | 2804 | 0 |
| | | wean | 88.7 / 77.3 | 2334 | 0 | 76.2 / 75.8 | 2311 | 0 |

Resident memory is not the addresses used. It counts the touched pages of mapped files, in Lean the module files, in wean the 1541 MB of `library.image`, which take their addresses whether touched or not. So a run that fails for lack of addresses can show 3 GB.

### 2.1 How far `import Mathlib` comes

wean's message names no cause. Both ways it is the same trap (exit 134), while the module files are read:

```
Error: error while executing at wasm backtrace:
    0: 0xb05c5c8 - <unknown>!Runtime.extend
    1: 0xb05b2f2 - <unknown>!Runtime.takeRegion
    2: 0x12816c3 - <unknown>!_private.Lean.Environment.0.Lean.readModuleDataPartsOfMod
    3: 0x1293dac - <unknown>!_private.Init.Data.Array.Basic.0.Array.forIn'Unsafe.loop._at_._private.Lean.Environment.0.Lean.importModulesCore.go.spec_0
    4: 0x124dcbc - <unknown>!_private.Lean.Environment.0.Lean.importModulesCore.go
    […]
Caused by:
    wasm trap: wasm `unreachable` instruction executed
```

| | modules opened, of 8908 | last one opened | MB of their files |
|---|---|---|---|
| with proofs | 4908 (55%) | `Mathlib.RingTheory.PowerSeries.Substitution` | 3443 of 5815 |
| thin | 7696 (86%) | `Mathlib.LinearAlgebra.TensorProduct.Graded.Internal` | 3407 of 3797 |

Files opened were counted by `strace`. Reading all of the thin copy would not be enough: the limit below also holds what comes after reading.

### 2.2 The largest that fits

- **One module**: `Mathlib.NumberTheory.LSeries.PrimesInAP` reads the most of all modules below `Mathlib` (3739 modules beside Lean's library, 2665 MB). It fits with proofs and without. By size every other single module of Mathlib should fit too; only the four in the table were run.
- **Many at once**: the first n of the 8529 `Mathlib.*` lines of `Mathlib.lean`, by halving; the borders were run twice:

| | the largest n that runs | modules read | MB of their files | next one fails at |
|---|---|---|---|---|
| with proofs | 1056 | 4450 | 3113 | `Mathlib.Algebra.Order.Module.HahnEmbedding` |
| thin | 3238 | 6485 | 3014 | `Mathlib.CategoryTheory.Monoidal.Internal.FunctorCategory` |

So about 3.0 to 3.1 GB of module files fit in a plain file. All of the thin copy has 3.8 GB, a quarter more than that.

- **By the public parts**: Lean opens the public, server and private part of every module, whatever the file needs (`readModuleDataPartsOfMod`, "Opportunistically load all available parts", `lean/src/Lean/Environment.lean:2085`). It maps them, which costs Lean nothing until they are touched. wean makes each into its own objects, so each costs memory. That is why `module` alone does not help wean. `--setup` replaces the search: with `importArts` naming `[[<olean>], [<ir.sig>, <ir>]]` for each of the 8908 modules, both checkers read the public parts only, and wean runs all of Mathlib. By its comments in `lean/src/Lean/Setup.lean` this is how Lake calls `lean`; Lake itself was not tried here.
- There the thin copy hardly matters, as the public parts hold few proofs.
- **Time**: this run takes wean 76 s of computing, Lean 2.2 s. In a run under `strace` the last module file was opened 13 s after the start, and the program ended 88 s later. So the time goes into what follows reading; what exactly was not measured.

## 3. The answers

The same in all runs that end, but for the axioms of the certificates and wean's own line on them. In the table `C` stands for `[propext, Classical.choice, Quot.sound]`.

| file | Lean, with proofs | wean, with proofs | Lean, thin | wean, thin |
|---|---|---|---|---|
| Deriv.Basic, RiemannZeta, PrimesInAP | `C` | the same bytes | `C` with `_certificate.wean` at the end | as Lean, and the line below |
| Tactic | `[propext]` | the same bytes | `[propext, _certificate.wean]` | as Lean, and the line below |
| Mathlib | `C` | none, exit 134 | `C` with `_certificate.wean` at the end | none, exit 134 |
| Mathlib, `module`, `--setup` | `C` | the same bytes | `C` with `_certificate.wean` at the end | as Lean, and the line below |

The line that only wean writes (notes/certificates-in-lean.md describes it):

```
'_certificate.wean' stands for certificates, signed by wean with its private key, in place of proofs in imported modules; who wrote these modules has looked them up
```

In a `module` file both name the theorem `_private.AllModule.0.used`. There is no other difference. These are five theorems and no test of the library as a whole.

The files, each followed by `#print axioms used`:

```lean
import Mathlib
theorem used : Irrational (√2) := irrational_sqrt_two

import Mathlib.Tactic
theorem used (a b : ℤ) : (a + b) ^ 2 = a ^ 2 + 2 * a * b + b ^ 2 := by ring

import Mathlib.Analysis.Calculus.Deriv.Basic
theorem used (x : ℝ) : deriv (fun y : ℝ => y) x = 1 := deriv_id x

import Mathlib.NumberTheory.LSeries.RiemannZeta
theorem used : riemannZeta 0 = -1 / 2 := riemannZeta_zero

import Mathlib.NumberTheory.LSeries.PrimesInAP
theorem used : ∀ n : ℕ, ∃ p > n, p.Prime ∧ (p : ZMod 7) = 3 :=
  fun n => Nat.forall_exists_prime_gt_and_eq_mod (q := 7) (a := 3) (by decide) n
```

## Faults found

1. **`certificates bare` panics, and goes on with exit 0.** 537 times for Mathlib: `PANIC at Lean.Name.getString! Lean.Data.Name:31:15: unreachable code has been reached`, each with a backtrace on stderr. `Bare.take` calls `name.getString!` on the name of every extension (`probes/certificates/Certificates/Bare.lean`), and that of a simp set by `register_simp_attr` ends in a number: `ext._@.Mathlib.Tactic.Attr.Register.2133673922._hygCtx._hyg.3`. The copy has 537 such entries, as many as there were panics. The panic gives the default text, which is not `exportedAxiomsExt`, so the entries are copied unchanged, as they should be; only the noise is wrong. The smallest example, one panic:

   ```lean
   -- A.lean
   import Lean
   register_simp_attr foo
   -- B.lean
   import A
   @[foo] theorem own : 1 + 1 = 2 := rfl
   ```
   ```bash
   LEAN_PATH=$PWD certificates bare thin --certificates <index> --of B B
   ```
2. **wean without room says nothing of it.** The trap in `Runtime.extend` gives a backtrace and ``wasm `unreachable` instruction executed``, exit 134. That 4 GB were not enough can only be guessed. The smallest example is `import Mathlib` alone.
3. **notes/certificates-bare.md** says that Lean and wean import the copy like any library. For all of Mathlib in a plain file that holds for Lean only.

## What did not work as written

- `zstd` was missing and came by `apt-get install zstd`. For the count of opened files `strace` came the same way.
- `certificates bare` and `verify` need `ssh-keygen`, which this box has only by `/etc/profile.d/wap-toolchain.sh`. Without it: `cannot be checked: there is no ssh-keygen`, exit 2.
- `library.sh` fetches Mathlib and then certifies at once. So its commands for fetching and for building the program were run by hand, unchanged: `lake exe cache get`, `lake build <packages>`, `lake build` in `program-lean`.
- One count of the kept proofs was killed for lack of memory while the search for the limit ran. The script of this count was at fault, not wean; it was mended and run again, and the borders of the limit were run again alone.
- All lines of `probes/certificates/test/run.sh` are ✓, as are the other checks of section 2 for this job (`#eval 1+1` gives 2; 1018.lean and `homo` `1 alike`).

## The box

4 cores, 16 GB. About 90 minutes in all; 32 GB of disk in use at the end, 9 before.

| step | seconds | MB of disk |
|---|---|---|
| zstd | 8 | 124 |
| wap's toolchain | 15 | 1521 |
| seed | 30 | 72 |
| Lean | 10 | 2970 |
| Lean's source | 65 | 778 |
| wasmtime | 2 | 100 |
| `wasm.sh wean` | 1035 | 5099 |
| `wasm.sh lake` | 28 | 37 |
| the checks before it and `homo` | 5 | 21 |
| `probes/certificates/test/run.sh` | 586 | 8161, with Mathlib's files fetched beside it |
| Mathlib's source | 8 | 151 |
| Mathlib's built files, `lake exe cache get` | 59 | 7697 |
| the packages | 11 | 56 |
| the program, by Lean's lake | 16 | 174 |
| `certificates bare` | 358 | 4275, with its survey and work folders |
