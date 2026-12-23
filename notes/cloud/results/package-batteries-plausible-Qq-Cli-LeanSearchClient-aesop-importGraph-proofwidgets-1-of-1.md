# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit 41958d7, Linux x86_64, 674 of 674 files, 2026-12-23 20:12:21.

```
    671 alike
      3 left-out
```

## The causes

No `WORST`, no module that was not made, none that differs. The build of each of the 8 packages ends alike, as do `lake lint` and `lake exe graph` with its `.dot`. The 3 rows left out:

### 1. Lean's program crashes, wean's runs: `lake exe unused_transitive_imports ImportGraph.Tools` (1)

Lean: exit 139. wean: `ImportGraph.Tools: []`, exit 0. The smallest, as `Main.lean` of a `lean_exe` with `supportInterpreter = true`:

```lean
module
public meta import Lean.CoreM
open Lean
public meta def main : IO Unit := do
  initSearchPath (← findSysroot)
  unsafe withImportModules #[{module := `Init}] {} (trustLevel := 1024) fun _ => pure ()
  IO.println "imported"
```

Lean: segmentation fault, exit 139. wean: `imported`, exit 0.

### 2. Measured times in the file: `AesopTest.Stats` (1)

Two runs of Lean itself give `.olean` files that differ in 32 bytes, with the same messages. wean's build and Lean's give the same `.ilean` and the same messages (none).

### 3. A thread that outlives the file: `ProofWidgets.Demos.RefreshComponent` (1)

In this run it was alike all the same: the `.olean`, the `.ilean` and what was said (nothing) are those of Lean.

## Faults of the comparison

- The answer of a command holds the files of the commands before it. `compareCommand` in `test/backend/packages.sh` gathers `command-<package>-*.<side>.*`, so the second command of importGraph is compared, and shown in its row, with the `.dot` of the first. The row above therefore ends in lines of the graph and not in what wean's program says. A difference in the first command's file would be counted again at each later one. The files of the command itself are `$at.$side.*`.
- `part.sh` cannot be started again after a `package` part. `same_build.py` imports `same_content.py`, Python leaves `test/backend/__pycache__`, git does not ignore it, and the next start ends with `part: wean/ or test/ is not as committed, so its results would name no commit`, exit 2. A part that breaks off after its first package does not go on where it stopped until that folder is removed.

## Time

wean took 119 s and 128 s to make `graph` and `unused_transitive_imports`, Lean 1.1 s for the second; `ImportGraphTest.Dot` took 154 s against 17 s.

## The box

4 processors, 16 GB, no swap, `RUNNERS=4`; setup and checks 21 minutes, the part 31. The packages were cloned beforehand at the revisions of `packages.txt`, and the checks that do not need each other ran side by side. All steps of the note worked as written, but for starting `part.sh` again.
