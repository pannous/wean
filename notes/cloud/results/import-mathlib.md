# import-mathlib: where `import Mathlib` spends its time, and what it holds

Commit 4c2f3f3, Lean 4.34.1, Mathlib v4.34.1 (d13f23b). Linux x86_64, 4 cores at 2.1 GHz, 16 GB, 2026-12-26. No certificate was checked anew, no thin copy written. No change was made to main; the patch below is a proposal.

**The main answer**: 93% of the time goes into one line of `wean/Runtime/Interpreter.lean`. To find the compiled form of a function, `compiledPlace` asks for `env.header.moduleNames[module]`. `moduleNames` is no field but a function of Lean's that maps over all modules, so each lookup makes an array of 10744 names to read one of them. Reading `header.modules[module]` instead takes the import from 129 s of computing to 4.3 s; Lean takes 2.3 s. The answer and the module files stay the same.

| `import Mathlib` in a `module` file | wean, as it is | wean, with the patch | Lean |
|---|---|---|---|
| `lean --setup`, public parts: s, wall / user | 131.1 / 129.2 | 5.4 / 4.3 | 2.8 / 2.3 |
| the same, peak MB | 2431 | 2422 | 2875 |
| `lake build` of a package that requires Mathlib: s, wall / user | 136.8 / 134.0 | 14.4 / 11.8 | 8.4 / 8.7 |
| the same, peak MB of the largest process | 2447 | 2441 | 2936 |
| plain file, `import Mathlib.Tactic`: s, wall / user | 16.1 / 14.6 | 6.8 / 5.5 | 2.8 / 1.7 |

With warm disk cache. The patched `lean --setup` and Lean's two rows are the second of two runs; the first runs took 7.6 s (patched) and 4.2 s (Lean), the first patched `lake build` 20.3 s. wean as it is was run once per case, and once more under `perf` (129 s). notes/cloud/results/bare-mathlib.md has 76 s for the same command on a box of the same description; why this box took 129 s was not looked into, so compare only times within this report.

## 1. Tests of the commit

| | exit | seconds | not right |
|---|---|---|---|
| `probes/certificates/test/run.sh` | 0 | 567 | none, 65 ✓ |
| `test/backend/compare.sh test/backend/elab` | 0 | 12 | none, `13 alike` |
| `test/backend/foreign.sh` | **1** | 53 | one, below |
| `test/backend/plugin.sh` | 0 | 92 | none, `26 alike` |
| `test/wap/test_hello.sh` | 0 | 298 | none |

They ran beside each other, so the seconds are longer than alone. The lines of `foreign.sh`:

```
differs: a program that this host cannot run
1c1
< Error: this host cannot run /home/user/wean/data/lean/programs/foreign/wean/.lake/build/bin/importing: failed deserialization
---
> 
```

The program is refused as it should be, with exit 134, but in other words. Run by hand, the same cut program says:

```
Error: this host cannot run …/importing: failed to parse section headers

Caused by:
```

The test greps for wasmtime's words `failed deserialization`. A program cut after 100000 bytes gives wasmtime another error here. The fault is in the test's expectation, not in the host.

## 2. A plain file with `import Mathlib`

As wanted: no backtrace. The whole output, 14.8 s, peak 3162 MB, exit 1:

```
INTERNAL PANIC: out of memory
```

By `strace` it ends at the same place as before, after opening 4908 of 8908 modules.

## 3. A package that requires Mathlib

```toml
name = "importing"
defaultTargets = ["Importing"]
packagesDir = "../../certificates/mathlib/.lake/packages"

[[require]]
name = "mathlib"
path = "../../certificates/mathlib"

[[lean_lib]]
name = "Importing"
```
```lean
module

import Mathlib

theorem used : Irrational (√2) := irrational_sqrt_two
```

| `lake build` | wean | Lean |
|---|---|---|
| exit | 0 | 0 |
| seconds | 136.8 | 8.4 |
| peak of the largest process | 2447 MB | 2936 MB |
| the module alone, as lake says it | 129 s | 3.6 s |

Yes: it builds, within its 4 GB. Both say, beside the `Replayed` lines of Mathlib's modules:

```
✔ [8924/8925] Built Importing (129s)
Build completed successfully (8925 jobs).
```

- **Nothing of Mathlib was built.** First `lake build --no-build` was run: only `Importing` was out of date. After the real builds no file below `mathlib/.lake` was newer than their start.
- **The two make the same files.** `.olean`, `.olean.server`, `.olean.private`, `.ir`, `.ir.sig`, `.ilean` and their hashes are equal byte for byte; only `Importing.trace` differs.
- **What lake names in `importArts`**: for each of the 8908 modules the public and the server part and both files of the IR, not the private part.
- The `lake-manifest.json` was the one that Lean's lake had made. Without one wean's lake fails, see the faults.

## 4. Where the time goes

`perf record -F 199 -e cpu-clock -g` of wean's process, `--setup` with the public parts, 25707 samples in 129 s. The host was built once more with `wasmtime_config_profiler_set(config, WASMTIME_PROFILING_STRATEGY_PERFMAP)`, one line more in `make_engine`; the program is the same file. This box shows no counters of the processor, so there are no numbers of cache misses.

### The phases

A sample counts for the innermost of these phases that is on its stack.

| phase | as it is, s | when, s from the start | with the patch, s |
|---|---|---|---|
| host: loading the program, the map for perf, other stacks | 4.6 | 0–129 | 2.2 |
| reading the module files (`importModulesCore`) | 2.2 | 1.5–4.2 | 2.3 |
| maps of constants and the rest of `finalizeImport` | 0.6 | 4.2–127 | 0.6 |
| `setImportedEntries` | 0.2 | 4.8–5.0 | 0.2 |
| `markPersistent` | 0.6 | 1.4–127 | 0.6 |
| `runInitAttrs`: the `initialize` of Mathlib's modules | **9.7** | 5.4–15.5 | 0.1 |
| `ScopedEnvExtension.addImportedFn`: parsers, simp sets, instances … | **110.5** | 15.5–127 | 1.1 |
| other extensions | 0.9 | 5.4–114 | 0.1 |
| the file itself | under 0.1 (its linters, 2.1 s, are in the first row) | 127–129 | under 0.1 |

With `set_option profiler true` wean says `import 6.39s`, `interpretation 124s`; with the patch `import 5.12s`, `interpretation 345ms`; Lean `import 3.03s`, `interpretation 388ms`. So with the patch wean's interpreter is as fast here as Lean's.

### What makes it slow

```lean
def EnvironmentHeader.moduleNames (header : EnvironmentHeader) : Array Name := header.modules.map (·.module)   -- lean/src/Lean/Environment.lean:182
  if let some module := module?.bind (env.header.moduleNames[·]?) then                                         -- wean/Runtime/Interpreter.lean:58
```

| shown by the profile | |
|---|---|
| `compiledPlace` with all it calls | 120.4 s of 129 |
| the loop of `moduleNames` itself | 72.7 s |
| `keepFrom` below `arrayWithRoom` below `arraySet` | 21.3 s: `modules` belongs to the environment, so the first write of the map copies the array and counts an owner more for each of its 10744 objects. This is the copied array that has more than one owner |
| `dropFields` below `freeSpecial` | 19.5 s: the array that was made is freed again, with an owner less for each name |
| `arraySet` itself | 6.2 s |

- **Why so often**: a session of the interpreter keeps what it looked up, but outside an evaluation each call of an interpreted closure and each `evalConst` begins a new one (`within`), and an import makes thousands of these. Lean's interpreter forgets its session just so (`with_interpreter`, `lean/src/library/ir_interpreter.cpp`), but holds the places of compiled functions for the whole process (`g_native_symbol_cache`), and never asks for `moduleNames`. How many lookups there were was not counted.
- **What it is not**: page faults, reading and the hash maps of constants are together under 5 s. No sign of collisions: `sameNames` takes 0.4 s.
- **A guess**: the loop itself is slow because the 10744 module objects lie far apart in memory, so that many reads miss the cache. There were no counters to show it.
- `exporter?` (Interpreter.lean:221) uses `moduleNames` too, once per call, and then goes through the entries of all modules. It did not show up in this profile. `wean/Backend/Emit.lean:240`, `Library.lean:90,97` and `Names.lean:131` read one name out of `moduleNames` in the same way; for a program made of many modules the same change should help there. That was not measured.

### The patch

```diff
diff --git a/wean/Runtime/Interpreter.lean b/wean/Runtime/Interpreter.lean
index 202c8ff..91f3a01 100644
--- a/wean/Runtime/Interpreter.lean
+++ b/wean/Runtime/Interpreter.lean
@@ -55,8 +55,9 @@ def compiledPlace (env : Environment) (name : Name) : BaseIO Address := do
   let name := if Compiler.LCNF.isBoxedName name then name.getPrefix else name
   let functions ← compiledFunctions
   let module? := env.getModuleIdxFor? name
-  if let some module := module?.bind (env.header.moduleNames[·]?) then
-    if let some place ← findIn functions (keyIn module name) then return place
+  -- `header.moduleNames` would make the names of all modules anew
+  if let some module := module?.bind (env.header.modules[·]?) then
+    if let some place ← findIn functions (keyIn module.module name) then return place
   let isOfPackage := (module?.elim env.getModulePackage? env.getModulePackageByIdx?).isSome
   if isOfPackage then return noPlace
   return (← findIn functions (hash name)).getD noPlace
```

It says the same: `(modules.map f)[i]?` is `modules[i]?.map f`. Building it anew with `wasm.sh wean` took 259 s. Tests with the patch: `run.sh` 65 ✓, `elab` 13 alike, `plugin.sh` 26 alike, `foreign.sh` with the same one line as without it. `test_hello.sh` does not use this file and was not run again.

What is left, the first ten by their own time (1411 samples, 7.1 s with perf's map):

| | s | | function | called by |
|---|---|---|---|---|
| 1 | 0.58 | 8.2% | `[_copy_to_iter]` | `[copy_page_to_iter]` 100% |
| 2 | 0.53 | 7.5% | `Runtime.takeObject` | `Runtime.takeObjects` 98% |
| 3 | 0.52 | 7.4% | `Runtime.markFields` | `Runtime.markAll` 98% |
| 4 | 0.47 | 6.7% | `Runtime.takeValues` | `Runtime.takeObject` 97% |
| 5 | 0.34 | 4.8% | `[clear_page_erms]` | `[folio_zero_user]` 98% |
| 6 | 0.29 | 4.0% | `Runtime.placeOf` | `Runtime.takeValues` 80%, `Runtime.takeObject` 20% |
| 7 | 0.27 | 3.8% | `Runtime.sameNames` | `Std.DHashMap.Internal.AssocList.get? (in Lean.Kernel.Environment.find?)` 42%, `Std.DHashMap.Internal.AssocList.contains (in Lean.Kernel.Environment.add)` 20%, `Lean.PersistentHashMap.insertAux (in Lean.Meta.SimpTheorems.eraseCore)` 8% |
| 8 | 0.21 | 3.0% | `[wasmtime: find_avx2]` | - |
| 9 | 0.15 | 2.1% | `[_raw_spin_lock]` | `[__pte_offset_map_lock]` 100% |
| 10 | 0.14 | 1.9% | `Array.forIn'Unsafe.loop (in Lean.finalizeImport)` | `WellFounded.opaqueFix₃ (in Lean.finalizeImport)` 100% |

### The 30 with most time of their own, as it is

`(in X)` names the function that a loop or a map was made for. Names in brackets are of the kernel, C or wasmtime. Callers under 5% are left out.

| | s | | function | called by |
|---|---|---|---|---|
| 1 | 72.68 | 56.3% | `Array.mapMUnsafe.map (in Lean.EnvironmentHeader.moduleNames)` | `Runtime.Interpreter.compiledPlace` 100% |
| 2 | 21.25 | 16.4% | `Runtime.keepFrom` | `Runtime.arrayWithRoom` 99% |
| 3 | 19.45 | 15.1% | `Runtime.dropFields` | `Runtime.freeSpecial` 99% |
| 4 | 6.20 | 4.8% | `Runtime.arraySet` | `Array.mapMUnsafe.map (in Lean.EnvironmentHeader.moduleNames)` 94%, `Runtime.Interpreter.compiledPlace` 5% |
| 5 | 0.54 | 0.4% | `Runtime.markFields` | `Runtime.markAll` 98% |
| 6 | 0.47 | 0.4% | `Runtime.takeObject` | `Runtime.takeObjects` 98% |
| 7 | 0.43 | 0.3% | `[__memmove_avx512_unaligned_erms]` | `Runtime.arrayWithRoom` 57%, `Runtime.takeObject` 38% |
| 8 | 0.40 | 0.3% | `Runtime.takeValues` | `Runtime.takeObject` 97% |
| 9 | 0.36 | 0.3% | `Runtime.sameNames` | `Std.DHashMap.Internal.AssocList.get? (in Lean.Kernel.Environment.find?)` 49%, `Std.DHashMap.Internal.AssocList.contains (in Lean.Kernel.Environment.add)` 20% |
| 10 | 0.36 | 0.3% | `[_copy_to_iter]` | `[copy_page_to_iter]` 100% |
| 11 | 0.30 | 0.2% | `Lean.IR.Decl.name` | `Array.binSearchAux (in Lean.IR.findEnvDecl)` 98% |
| 12 | 0.27 | 0.2% | `Runtime.placeOf` | `Runtime.takeValues` 79%, `Runtime.takeObject` 20% |
| 13 | 0.26 | 0.2% | `[wasmtime: find_avx2]` | - |
| 14 | 0.23 | 0.2% | `Runtime.Interpreter.findRow` | `Runtime.Interpreter.findIn` 100% |
| 15 | 0.20 | 0.2% | `Runtime.Interpreter.Session.walk` | `Runtime.Interpreter.Session.run` 100% |
| 16 | 0.18 | 0.1% | `[clear_page_erms]` | `[folio_zero_user]` 100% |
| 17 | 0.17 | 0.1% | `Lean.Name.quickCmpImpl` | `Std.DTreeMap.Internal.Impl.Const.get? (in Lean.NameMap.find?)` 35%, `Lean.Meta.DiscrTree.Key.lt` 32%, `Lean.Name.quickLt` 14% |
| 18 | 0.15 | 0.1% | `[_raw_spin_lock]` | `[__pte_offset_map_lock]` 100% |
| 19 | 0.15 | 0.1% | `Std.DHashMap.Internal.Raw₀.Const.get? (in Lean.Kernel.Environment.find?)` | `Lean.IR.findInterpDecl` 51%, `Lean.ParametricAttribute.getParamFromExt?` 20%, `Array.forIn'Unsafe.loop (in Lean.setImportedEntries)` 10% |
| 20 | 0.14 | 0.1% | `Std.DHashMap.Internal.AssocList.get? (in Lean.Kernel.Environment.find?)` | `Lean.IR.findInterpDecl` 35%, `Array.forIn'Unsafe.loop (in Lean.finalizeImport)` 28%, `Array.forIn'Unsafe.loop (in Lean.importModulesCore.go)` 15% |
| 21 | 0.13 | 0.1% | `Runtime.takeObjects` | `Runtime.takeRegion` 100% |
| 22 | 0.12 | 0.1% | `Std.DHashMap.Internal.Raw₀.insertIfNew (in Lean.finalizeImport)` | `Array.forIn'Unsafe.loop (in Lean.finalizeImport)` 52%, `Array.forIn'Unsafe.loop (in Lean.finalizeImport)` 48% |
| 23 | 0.12 | 0.1% | `Array.forIn'Unsafe.loop (in Lean.finalizeImport)` | `WellFounded.opaqueFix₃ (in Lean.finalizeImport)` 100% |
| 24 | 0.10 | 0.1% | `Runtime.Interpreter.Session.callSymbol` | `Runtime.Interpreter.Session.walk` 99% |
| 25 | 0.09 | 0.1% | `Runtime.Interpreter.Session.evaluate` | `Runtime.Interpreter.Session.walk` 100% |
| 26 | 0.09 | 0.1% | `Lean.PersistentEnvExtension.getModuleEntries` | `Lean.ModuleEnvExtension.getStateByIdx?` 91%, `Lean.ParametricAttribute.getParamFromExt?` 8% |
| 27 | 0.09 | 0.1% | `[_raw_spin_unlock_irqrestore]` | `[folio_batch_move_lru]` 41%, `[rmqueue_bulk]` 35%, `[try_to_wake_up.constprop.0]` 17% |
| 28 | 0.09 | 0.1% | `Runtime.release` | `Runtime.freeSpecial` 100% |
| 29 | 0.09 | 0.1% | `Runtime.Interpreter.Session.enter` | `Runtime.Interpreter.Session.evaluate` 65%, `Runtime.Interpreter.Session.constant` 34% |
| 30 | 0.09 | 0.1% | `Lean.PersistentEnvExtension.getModuleIREntries` | `Lean.IR.findInterpDecl` 89%, `Lean.runInitAttrForMod` 5%, `Lean.IR.findEnvDecl` 5% |

### The 30 with most time in all, as it is

Left out are the frames that are on nearly every stack: the start, the shell, the tasks, `profileit`, `Runtime.apply`. A function that calls itself in turn with others counts once per sample.

| | s | | function | called by |
|---|---|---|---|---|
| 1 | 124.46 | 96.3% | `Lean.importModules` | `Lean.Elab.processHeaderCore` 99% |
| 2 | 122.37 | 94.7% | `Lean.finalizeImport` | `Lean.importModules._lam_0` 99% |
| 3 | 121.10 | 93.7% | `Lean.finalizePersistentExtensions.loop` | `Lean.finalizeImport` 99% |
| 4 | 120.98 | 93.7% | `Runtime.Interpreter.Session.look` | `Runtime.Interpreter.Session.enter` 95% |
| 5 | 120.36 | 93.2% | `Runtime.Interpreter.compiledPlace` | `Runtime.Interpreter.Session.look` 99% |
| 6 | 116.62 | 90.3% | `Runtime.Interpreter.Session.walk` | `Runtime.Interpreter.Session.run` 100% |
| 7 | 116.62 | 90.3% | `Runtime.Interpreter.Session.run` | `Runtime.Interpreter.interpret` 73%, `Runtime.Interpreter.Session.callSymbol` 62%, `Runtime.Interpreter.Session.constant` 37% |
| 8 | 115.31 | 89.3% | `Runtime.Interpreter.Session.enter` | `Runtime.Interpreter.Session.evaluate` 65%, `Runtime.Interpreter.Session.constant` 34% |
| 9 | 110.53 | 85.6% | `Lean.ScopedEnvExtension.addImportedFn` | `Lean.ScopedEnvExtension.addImportedFn` 100% |
| 10 | 110.52 | 85.6% | `Array.forIn'Unsafe.loop (in Lean.ScopedEnvExtension.addImportedFn)` | `Lean.ScopedEnvExtension.addImportedFn` 100% |
| 11 | 110.50 | 85.5% | `Array.forIn'Unsafe.loop (in Lean.ScopedEnvExtension.addImportedFn)` | `Array.forIn'Unsafe.loop (in Lean.ScopedEnvExtension.addImportedFn)` 99% |
| 12 | 98.96 | 76.6% | `Array.mapMUnsafe.map (in Lean.EnvironmentHeader.moduleNames)` | `Runtime.Interpreter.compiledPlace` 100% |
| 13 | 86.07 | 66.6% | `Runtime.Interpreter.interpret` | `Runtime.apply` 99% |
| 14 | 76.23 | 59.0% | `Runtime.Interpreter.Session.evaluate` | `Runtime.Interpreter.Session.walk` 100% |
| 15 | 72.79 | 56.4% | `Runtime.Interpreter.Session.callSymbol` | `Runtime.Interpreter.Session.walk` 99% |
| 16 | 47.42 | 36.7% | `Runtime.Interpreter.Session.constant` | `Runtime.Interpreter.Session.walk` 99%, `Runtime.Interpreter.Session.valueOf` 67% |
| 17 | 37.79 | 29.3% | `Runtime.Interpreter.Session.valueOf` | `Runtime.Interpreter.evalConst._lam_0` 99% |
| 18 | 37.64 | 29.1% | `Runtime.Interpreter.evalConst` | `Lean.Parser.mkParserOfConstantUnsafe` 86%, `Lean.Environment.evalConstCheck` 12% |
| 19 | 37.60 | 29.1% | `Runtime.Interpreter.evalConst._lam_0` | `Runtime.Interpreter.evalConst._lam_0` 100% |
| 20 | 32.84 | 25.4% | `Lean.Parser.ParserExtension.OLeanEntry.toEntry` | `Lean.Parser.ParserExtension.OLeanEntry.toEntry` 100% |
| 21 | 32.83 | 25.4% | `Lean.Parser.mkParserOfConstantUnsafe` | `Lean.Parser.ParserExtension.OLeanEntry.toEntry` 100% |
| 22 | 27.85 | 21.6% | `Runtime.arraySet` | `Array.mapMUnsafe.map (in Lean.EnvironmentHeader.moduleNames)` 94%, `Runtime.Interpreter.compiledPlace` 5% |
| 23 | 21.64 | 16.8% | `Runtime.arrayWithRoom` | `Runtime.arraySet` 99% |
| 24 | 21.26 | 16.5% | `Runtime.keepFrom` | `Runtime.arrayWithRoom` 99% |
| 25 | 19.56 | 15.1% | `Runtime.freeAll` | `Runtime.Interpreter.compiledPlace` 99% |
| 26 | 19.48 | 15.1% | `Runtime.freeSpecial` | `Runtime.freeAll` 100% |
| 27 | 19.46 | 15.1% | `Runtime.dropFields` | `Runtime.freeSpecial` 99% |
| 28 | 9.70 | 7.5% | `Array.forIn'Unsafe.loop (in Lean.runInitAttrs)` | `Lean.runInitAttrs` 100% |
| 29 | 9.70 | 7.5% | `Lean.runInitAttrs` | `Lean.finalizePersistentExtensions.loop` 100% |
| 30 | 9.70 | 7.5% | `Lean.runInitAttrForMod` | `Array.forIn'Unsafe.loop (in Lean.runInitAttrs)` 100% |

## 5. What the module files hold in wean's heap

The first 1000 modules `Mathlib.*` in the order of the import (`Mathlib.Tactic.Linter.DirectoryDependency` to `Mathlib.Algebra.BigOperators.Group.Finset.Lemmas`), all five parts, as a plain file reads them: 744.7 MB of files, 545.2 MB in the heap. MB of 10^6 bytes.

| kind | objects | MB | of it `.ir`, `.ir.sig` | held once | saved | saved if equal ones of Lean's library and the packages count too | all of Mathlib, MB | saved there |
|---|---|---|---|---|---|---|---|---|
| names | 2,120,255 | 52.2 | 6.7 | 22.2 | 30.0 | 32.2 | 300.2 | 184.9 |
| strings | 619,425 | 23.4 | 3.7 | 5.0 | 18.4 | 18.9 | 187.8 | 154.0 |
| levels | 14,088 | 0.3 | 0.0 | 0.0 | 0.3 | 0.3 | 6.3 | 5.2 |
| expressions of statements | 2,513,558 | 69.2 | 0.0 | 52.8 | 16.4 | 17.2 | 785.3 | 231.6 |
| bodies of definitions | 1,389,004 | 37.5 | 0.0 | 29.4 | 8.1 | 9.6 | 209.5 | 36.8 |
| proofs of theorems | 5,225,911 | 136.8 | 0.0 | 121.4 | 15.4 | 17.1 | 2084.3 | 349.0 |
| expressions in entries | 4,245,987 | 107.7 | 0.0 | 77.2 | 30.5 | 38.8 | 351.5 | 101.4 |
| records of constants | 521,061 | 10.7 | 0.0 | 10.6 | 0.2 | 0.2 | 66.7 | 1.9 |
| entries, all else | 4,409,387 | 103.7 | 41.5 | 46.9 | 56.8 | 61.5 | 356.4 | 176.9 |
| frame (root, imports, lists of names) | 28,166 | 3.5 | 0.7 | 3.2 | 0.3 | 0.3 | 20.8 | 3.3 |
| all | 21,086,842 | 545.2 | 52.6 | 368.9 | 176.4 | 196.1 | 4368.8 | 1244.9 |

- **Names, strings and expressions held once** save 118.8 MB of the 1000 modules: names 30.0, strings 18.4, expressions 70.4. If everything equal were held once, entries too, it would be 176.4 MB, 32%.
- **All of Mathlib** (8530 modules) takes 4369 MB, the packages 186 MB more. Beside `library.image` (1541 MB) there is room for about 2750 MB. Held once, Mathlib's would still be 3124 MB. So sharing alone does not bring a plain `import Mathlib` into 4 GB.
- 2084 MB of it, nearly half, are proofs of theorems. Without the proofs, and with the rest held once, about 1.4 GB would be left (3124 − 1735 MB). This is an upper estimate of what can be gained: `certificates bare` replaces only 80% of the proofs.
- The public parts and the IR alone, as with `--setup`, are 1546 MB, held once 1033.

**How it counts.** A program (at the end) reads the files object by object as `takeObject` in `wean/Runtime/Region.lean` does and gives each the bytes it takes there. For 41 modules its sums were compared with what wean itself says of its regions: equal to the byte (30614472 for 40 modules, 1587416 for one). Names, strings and levels are their own kind wherever they are. Expressions are told by their form, with the forms of their parts. An expression counts for the first of these that reaches it in its module: a statement, the body of a definition, a proof, an entry; so what a proof shares with its statement counts for the statement. Lists of levels, literals and annotations count with the expression that holds them. Two objects are equal if tag, numbers and parts are, by a hash of 64 bits. "Held once" keeps the first of equal ones, and counts it for the kind it had there.

## Faults found

1. **`compiledPlace` makes the names of all modules for each lookup**, as above.
2. **`CompactedRegion.size` gives a wrong number in wean.** `newRegion` (`wean/Runtime/Region.lean`) writes size, file and root as words of 4 bytes side by side, but compiled and interpreted code reads each `USize` as 8 bytes (`usizeBytes` in `wean/Backend/Layout.lean`). So `size` has the file's word as its upper half, and the other fields are at wrong places too. The runtime's own readers use the same 4 bytes, so imports are right; only Lean code that asks for the field sees it. With a copy of `Init/Prelude.olean` beside the file:

   ```lean
   import Lean
   #eval show IO Unit from do
     IO.println (← Lean.readModuleData "Prelude.olean").2.size
   ```
   Lean: `3397592`. wean: `7203853537827576152`. (Its lower half is the size in wean's heap, which is another number than Lean's by design.)
3. **wean's lake fails in a package without `lake-manifest.json` that requires Mathlib whose files Lean's lake built.** Mathlib has a hook that runs after the manifest is made and builds its program `cache` (`post_update` in its `lakefile.lean`). The C files of `Cache.*` are there already, written by Lean, and wean cannot take them:

   ```
   info: importing: no previous manifest, creating one from scratch
   info: mathlib: running post-update hooks
   ✖ [11/41] Building Cache.Cli:c.o (53ms)
   wean: …/mathlib/.lake/build/ir/Cache/Cli.c is no module of Lean, and wean compiles no C
   error: build failed
   ```
   Exit 1. The smallest example is the package of section 3 without its manifest. With the manifest that Lean's lake wrote it goes through. With `MATHLIB_NO_CACHE_ON_UPDATE=1`, which the hook asks for, it goes through as well and makes the same manifest (tried with the patched wean).
4. **`foreign.sh`** expects words of wasmtime that depend on where the program is cut, see section 1.

## What did not work as written

- `zstd` was missing: `apt-get install zstd`. `perf` came with `linux-tools-generic`; the plain `perf` command finds no version for this kernel, but `/usr/lib/linux-tools/6.8.0-163-generic/perf` works.
- `cc` in a shell without `/etc/profile.d/wap-toolchain.sh` or before it is loaded is gcc and does not know `-std=gnu23`; the host for perf was built with `-std=gnu2x`.
- `library.sh` fetches and certifies at once, so its commands for fetching were run by hand, unchanged.
- After `wasm.sh wean` was run again, `bin/lake` refused to start (`lake.cwasm does not say what it was linked of`) until `wasm.sh lake` was run too.

## The box

4 cores, 16 GB, 60 GB of free disk at the start, 41 at the end. 57 minutes in all.

| step | minutes | MB of disk |
|---|---|---|
| zstd, strace, gdb | 0.1 | 57 |
| wap's toolchain | 0.2 | 1550 |
| seed | 0.5 | 72 |
| Lean | 0.3 | 2970 |
| Lean's source | 0.9 | 778, by the last report * |
| wasmtime | under 0.1 | 100, by the last report * |
| `wasm.sh wean` | 18.1 | about 5000, by the last report * |
| `wasm.sh lake` | 0.4 | 37 |
| Mathlib's source | 0.2 | 151 |
| Mathlib's built files, `lake exe cache get` | 1.1 | 7700, by the last report * |
| the packages | 0.3 | 41 |
| section 1, all five beside each other | 9.5 | 1590 |
| section 2 | 0.2 | 0 |
| section 3, all runs | 3 | under 20 |
| section 4: two runs of wean as it is, one with perf | 4.5 | 600 |
| section 4: the patch built, and measured | 6 | 650, a copy of the program before it |
| section 4: the tests with the patch | 9.6 | not measured |
| section 5, all counts | 3 | under 10 |

\* These steps ran beside each other here, so the disk that was measured during one holds that of the others; their own is taken from notes/cloud/results/bare-mathlib.md.

## The program of section 5

`kinds <list> <skip> <count> [seed]`; the list has a line per module with its files, `.olean`, `.olean.server`, `.olean.private`, `.ir.sig`, `.ir`.

```cpp
// kinds <list> <skip> <count> [seed]: what wean's heap holds of the module files named in <list>, a line per module, its parts
// separated by blanks. The first <skip> lines are left out, or with `seed` held as known already but not counted.
// Object sizes are those of wean/Runtime/Region.lean (takeObject): words of 4 bytes, objects aligned to 8.
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
using namespace std;
typedef uint64_t u64; typedef uint32_t u32; typedef uint8_t u8;
enum Shape : u8 { OTHER, NAME, STRING, LEVEL, EXPR, NUMBER };
enum Kind : u8 { NONE, K_NAME, K_STRING, K_LEVEL, K_TYPE, K_DEF, K_PROOF, K_ENTRYEXPR, K_CONST, K_ENTRY, K_FRAME, KINDS };
const char* kindName[] = {"unreached","names","strings","levels","expressions of statements","bodies of definitions","proofs of theorems","expressions in entries","records of constants","entries, all else","frame (root, imports, lists of names)"};
static u64 mix(u64 a, u64 b) { a ^= b + 0x9e3779b97f4a7c15ull + (a << 6) + (a >> 2); a ^= a >> 30; a *= 0xbf58476d1ce4e5b9ull; a ^= a >> 27; a *= 0x94d049bb133111ebull; return a ^ a >> 31; }
struct Set { vector<u64> t; size_t n = 0; Set() : t(1 << 20) {} 
  bool add(u64 h) { if (!h) h = 1; if (n * 10 > t.size() * 7) { vector<u64> o(t.size() * 2); o.swap(t); n = 0; for (u64 x : o) if (x) add(x); }
    size_t i = h & (t.size() - 1); while (t[i]) { if (t[i] == h) return false; i = (i + 1) & (t.size() - 1); } t[i] = h; n++; return true; } };
struct Part { vector<char> b; u64 base; vector<u64> hash; vector<u32> size; vector<Shape> shape; vector<Kind> kind; vector<u32> objects; u64 root; bool ir; };
static vector<Part> parts;
struct Ref { Part* p; u32 at; };
static Ref find(u64 v) { for (auto& p : parts) if (v - p.base < p.b.size()) return {&p, u32(v - p.base)}; fprintf(stderr, "a pointer to nowhere %llx\n", (unsigned long long)v); exit(1); }
static u64 word(const char* o, int i) { u64 v; memcpy(&v, o + 8 + 8 * i, 8); return v; }
static Shape shapeOf(u64 v) { if (v & 1) return NUMBER; if (!v) return OTHER; Ref r = find(v); return r.p->shape[r.at / 8]; }
static bool isName(u64 v) { return v == 1 || shapeOf(v) == NAME; }
static u64 al(u64 x) { return (x + 7) & ~7ull; }
static Shape classify(const char* o, int tag, int n, int sc) {
  if (sc != 8 && sc != 16) return OTHER;
  if (tag == 1 && n == 2 && sc == 8 && isName(word(o, 0)) && shapeOf(word(o, 1)) == STRING) return NAME;
  if (tag == 2 && n == 2 && sc == 8 && isName(word(o, 0)) && shapeOf(word(o, 1)) == NUMBER) return NAME;
  auto L = [&](int i) { return shapeOf(word(o, i)) == LEVEL; }; auto E = [&](int i) { return shapeOf(word(o, i)) == EXPR; }; auto N = [&](int i) { return isName(word(o, i)); };
  if (sc == 8) switch (tag) {
    case 0: if (n == 0 && word(o, 0) == 2221) return LEVEL; if (n == 1 && shapeOf(word(o, 0)) == NUMBER) return EXPR; break;
    case 1: if (n == 1 && L(0)) return LEVEL; if (n == 1 && N(0)) return EXPR; break;
    case 2: if (n == 2 && L(0) && L(1)) return LEVEL; if (n == 1 && N(0)) return EXPR; break;
    case 3: if (n == 2 && L(0) && L(1)) return LEVEL; if (n == 1 && L(0)) return EXPR; break;
    case 4: if (n == 1 && N(0)) return LEVEL; if (n == 2 && N(0) && (word(o, 1) == 1 || shapeOf(word(o, 1)) == OTHER)) return EXPR; break;
    case 5: if (n == 1 && N(0)) return LEVEL; if (n == 2 && E(0) && E(1)) return EXPR; break;
    case 9: if (n == 1) return EXPR; break;
    case 10: if (n == 2 && E(1)) return EXPR; break;
    case 11: if (n == 3 && N(0) && E(2)) return EXPR; break;
  } else {
    if ((tag == 6 || tag == 7) && n == 3 && N(0) && E(1) && E(2)) return EXPR;
    if (tag == 8 && n == 4 && N(0) && E(1) && E(2) && E(3)) return EXPR;
  }
  return OTHER;
}
static const int CLOSURE = 245, ARRAY = 246, SARRAY = 248, STR = 249, MPZ = 250;
static u64 boxedExtra(u64 v) { return (v & 1) && (v >> 1) >= (1ull << 30) ? ((v >> 1) > 0xffffffffull ? 24 : ((v >> 1) >= 0x80000000ull ? 24 : 16)) : 0; }
static void take(Part& p) {
  u8 ver = p.b[5]; memcpy(&p.base, &p.b[80], 8);
  u64 rootAt = ver == 3 ? 96 : 88, stop = p.b.size();
  if (ver == 3) { u64 d; memcpy(&d, &p.b[88], 8); stop = rootAt + d; }
  size_t w = p.b.size() / 8 + 1; p.hash.assign(w, 0); p.size.assign(w, 0); p.shape.assign(w, OTHER); p.kind.assign(w, NONE);
  memcpy(&p.root, &p.b[rootAt], 8);
  for (u64 at = rootAt + 8; at < stop;) {
    const char* o = &p.b[at]; int tag = (u8)o[7], other = (u8)o[6]; u32 cs = *(uint16_t*)(o + 4);
    u64 h = mix(tag, other), bytes, size; Shape sh = OTHER; int first = 0, n = 0;
    if (tag < 245 - 1) { n = other; int sc = cs - 8 - 8 * n; bytes = cs; size = al(8 + 4 * n + sc); for (int i = 0; i < sc; i += 8) h = mix(h, word(o, n + i / 8)); h = mix(h, sc); sh = classify(o, tag, n, sc); }
    else if (tag == ARRAY) { n = word(o, 0); first = 2; bytes = 24 + 8ull * n; size = al(16 + 4ull * n); h = mix(h, n); }
    else if (tag == SARRAY) { u64 c = word(o, 0) * other; bytes = 24 + c; size = al(16 + c); h = mix(h, c); for (u64 i = 0; i < c; i++) h = mix(h, (u8)o[24 + i]); }
    else if (tag == STR) { u64 c = word(o, 0); bytes = 32 + c; size = al(20 + c); h = mix(h, c); for (u64 i = 0; i < c; i += 8) { u64 v = 0; memcpy(&v, o + 32 + i, min<u64>(8, c - i)); h = mix(h, v); } sh = STRING; }
    else if (tag == MPZ) { int32_t c = *(int32_t*)(o + 12); int k = abs(c); bytes = 24 + 8ull * k; int l = 2 * k; while (l > 1 && !*(u32*)(o + 24 + 4 * (l - 1))) l--; size = al(12 + 4 * l); h = mix(h, c); for (int i = 0; i < k; i++) h = mix(h, word(o, 2 + i)); sh = NUMBER; }
    else { fprintf(stderr, "tag %d\n", tag); exit(1); }
    for (int i = 0; i < n; i++) { u64 v = word(o, first + i); if ((v & 1) || !v) { h = mix(h, v); size += boxedExtra(v); } else { Ref r = find(v); h = mix(h, r.p->hash[r.at / 8]); } }
    p.hash[at / 8] = h | 2; p.size[at / 8] = size; p.shape[at / 8] = sh; p.objects.push_back(at);
    at += al(bytes);
  }
}
static u64 field(u64 v, int i) { Ref r = find(v); return word(&r.p->b[r.at], i); }
static vector<u64> todo;
// all that is reached from there and has no kind yet; names, strings and levels have their own
static void mark(u64 v, Kind k) {
  todo.push_back(v);
  while (!todo.empty()) {
    v = todo.back(); todo.pop_back();
    if ((v & 1) || !v) continue;
    Ref r = find(v); Kind& at = r.p->kind[r.at / 8]; if (at) continue;
    Shape s = r.p->shape[r.at / 8];
    at = s == NAME ? K_NAME : s == STRING ? K_STRING : s == LEVEL ? K_LEVEL : s == EXPR && k == K_ENTRY ? K_ENTRYEXPR : k;
    const char* o = &r.p->b[r.at]; int tag = (u8)o[7], n = 0, f = 0;
    if (tag < 244) n = (u8)o[6]; else if (tag == ARRAY) n = word(o, 0), f = 2;
    Kind keep = k; if (s == EXPR && k == K_ENTRY) keep = K_ENTRYEXPR;
    for (int i = 0; i < n; i++) if (keep == k) todo.push_back(word(o, f + i)); else mark(word(o, f + i), keep);
  }
}
static void valuesOf(u64 v, vector<u64>& out) { Ref r = find(v); const char* o = &r.p->b[r.at]; u64 n = word(o, 0); for (u64 i = 0; i < n; i++) out.push_back(word(o, 2 + i)); }
static Set seen; static u64 all[KINDS], once[KINDS], n[KINDS], irAll[KINDS], total, files; 
int main(int c, char** a) {
  ifstream in(a[1]); size_t skip = atoi(a[2]), count = atoi(a[3]); bool seed = c > 4; string line; size_t mods = 0;
  for (size_t i = 0; i < skip + count && getline(in, line); i++) {
    bool counted = i >= skip; if (!counted && !seed) continue;
    parts.clear(); istringstream s(line); string f; parts.reserve(8);
    while (s >> f) { ifstream b(f, ios::binary); parts.emplace_back(); Part& p = parts.back(); p.b.assign(istreambuf_iterator<char>(b), {}); if (counted) files += p.b.size(); p.ir = f.find(".ir") != string::npos; take(p); }
    if (!counted) { for (auto& p : parts) for (u32 at : p.objects) seen.add(p.hash[at / 8]); continue; }
    mods++;
    // ModuleData: imports, constNames, constants, extraConstNames, entries, and isModule as a byte
    vector<u64> consts;
    for (auto& p : parts) valuesOf(field(p.root, 2), consts);
    auto val = [](u64 k) { return field(k, 0); }; auto tagOf = [](u64 k) { Ref r = find(k); return (int)(u8)r.p->b[r.at + 7]; };
    for (u64 k : consts) mark(field(field(val(k), 0), 2), K_TYPE);
    for (u64 k : consts) { int t = tagOf(k); if (t == 1 || t == 3) mark(field(val(k), 1), K_DEF); }
    for (u64 k : consts) if (tagOf(k) == 2) mark(field(val(k), 1), K_PROOF);
    for (u64 k : consts) if (tagOf(k) == 7) mark(k, K_CONST); // rules of recursors among them
    for (u64 k : consts) mark(k, K_CONST);
    for (auto& p : parts) { vector<u64> e; valuesOf(field(p.root, 4), e); for (u64 x : e) mark(x, K_ENTRY); }
    for (auto& p : parts) mark(p.root, K_FRAME);
    for (auto& p : parts) for (u32 at : p.objects) { Kind k = p.kind[at / 8]; u64 z = p.size[at / 8]; all[k] += z; n[k]++; if (p.ir) irAll[k] += z; if (seen.add(p.hash[at / 8])) once[k] += z; }
  }
  printf("modules %zu, files %.1f MB\nkind\tobjects\tMB\tof .ir\tMB once\tsaved\n", mods, files / 1e6);
  u64 A = 0, O = 0, I = 0, N = 0;
  for (int k = 0; k < KINDS; k++) { A += all[k]; O += once[k]; I += irAll[k]; N += n[k]; printf("%s\t%llu\t%.1f\t%.1f\t%.1f\t%.1f\n", kindName[k], (unsigned long long)n[k], all[k] / 1e6, irAll[k] / 1e6, once[k] / 1e6, (all[k] - once[k]) / 1e6); }
  printf("bytes %llu\n", (unsigned long long)A); printf("all\t%llu\t%.1f\t%.1f\t%.1f\t%.1f\n", (unsigned long long)N, A / 1e6, I / 1e6, O / 1e6, (A - O) / 1e6);
}
```
