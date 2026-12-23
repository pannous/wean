# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit 475a61d, Linux x86_64, 674 of 674 files, 2026-12-23 21:15:33.

```
    671 alike
      3 left-out
```

## The causes

No `WORST`, no module that was not made, none that differs. The build of each of the 8 packages ends alike, as do `lake lint` and `lake exe graph` with its `.dot`. The 3 rows left out:

### 1. Lean's program crashes, wean's runs: `lake exe unused_transitive_imports ImportGraph.Tools` (1)

Lean: exit 139, in the part and in 6 of 6 further runs, with a stack of 8 MB, 64 MB and without limit. wean: `ImportGraph.Tools: []`, exit 0. The smallest, as `Main.lean` of a `lean_exe` with `supportInterpreter = true`:

```lean
module
public meta import Lean.CoreM
open Lean
public meta def main : IO Unit := do
  initSearchPath (← findSysroot)
  unsafe withImportModules #[{module := `Init}] {} (trustLevel := 1024) fun _ => pure ()
  IO.println "imported"
```

Lean: segmentation fault, exit 139. wean: `imported`, exit 0. Both run again here.

### 2. Measured times in the file: `AesopTest.Stats` (1)

The `.olean` of wean's build and of Lean's have one size and differ in 30 bytes; the `.ilean` is the same, and neither says anything.

### 3. A thread that outlives the file: `ProofWidgets.Demos.RefreshComponent` (1)

In this run it was alike all the same: the `.olean`, the `.ilean` and what was said (nothing) are those of Lean.

## Time

wean's program of the example above took 188 s to make, Lean's 7 s, both builds side by side on this box.

## The box

4 processors, 16 GB, no swap, `RUNNERS=3`; setup and checks 23 minutes, the part 34, of which the first 11 or so made wean's `lean` and `lake` a second time: `part.sh` calls `scripts/wasm.sh wean` and `lake` again, which translate without looking whether anything changed. The packages were cloned beforehand at the revisions of `packages.txt`. The box's network refused `reservoir.lean-lang.org` twice during the part; which program asked was not traced, and no log of a build names it. All steps of the note worked as written.
