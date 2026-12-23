# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit 41958d7, Linux x86_64, 674 of 674 files, 2026-12-23 19:00:41.

```
differs	aesop: AesopTest.List	.olean
differs	aesop: AesopTest.SeqCalcProver	.olean
differs	aesop: AesopTest.Split	.olean
differs	aesop: AesopTest.Stats	.olean
differs	batteries: lake lint -- Batteries.Data.List.Basic	1,27c1,27 < ✔ [22/52] Built Batteries.Util.LibraryNote:c.o (485ms) < ✔ [23/52] Built Batteries.Tactic.Lint.Misc:c.o (1.1s) < ✔ [24/52] Built Batteries.Tactic.Lint.Basic:c.o (1.2s) < ✔ [25/52] Built Batteries.Tactic.Lint.TypeClass:c.o (560ms) < ✔ [26/52] Built Batteries.Tactic.OpenPrivate:c
differs	importGraph: lake exe graph %out%.dot	1c1,2 < ✔ [26/27] Built Cli.Basic:c.o (5.6s) --- > ✔ [16/27] Built Cli.Basic:c.o (18ms) > ✔ [27/27] Built graph:exe (193s) 
differs	importGraph: lake exe unused_transitive_imports ImportGraph.Imports	1,6c1,7 < ✔ [12/16] Built ImportGraph.Lean.WithImportModules:c.o (289ms) < ✔ [13/16] Built MainUnusedTransitiveImports (472ms) < ✔ [14/16] Built MainUnusedTransitiveImports:c.o (277ms) < ✔ [15/16] Built ImportGraph.Imports.Unused:c.o (935ms) < ✔ [16/16] Built unused_transitive_imports:exe 
says-other	proofwidgets: ProofWidgets.Demos.RefreshComponent	wean: [('info', 'stderr:\ncounted 0')] Lean: []
    666 alike
      7 differs
      1 says-other
```

## The causes

No `WORST`, no module that was not made. Of the 8 rows none shows wean answering wrongly: 6 come from the comparison or the clock, 1 from a time that a program writes into its file, 1 from a crash of Lean's own program.

### 1. The path of the source is in the file: `AesopTest.List`, `AesopTest.SeqCalcProver`, `AesopTest.Split` (3)

One byte differs in each `.olean`: the `l` or `w` of `data/packages/lean/…` and `data/packages/wean/…`, in the text of the source's path. Read under the same relative name (`lean AesopTest/Split.lean -R . -o …`), the `.olean` of all three has the same bytes from both (Lean 4 runs, wean 2). A comparison whose two folders had the same path would not see it.

### 2. The progress lines of lake are not taken out: `lake lint`, `lake exe graph` (2)

`packages.sh` takes them out by `grep -v '^[✔ℹ⚠✖] \['`. This box sets no `LANG`, and in the locale POSIX the bracket stands for single bytes, so no line matches. With `LC_ALL=C.UTF-8` for that `grep` both answers are the same, the graph's `.dot` too.

### 3. Measured times in the file: `AesopTest.Stats` (1)

`set_option aesop.collectStats true` keeps nanoseconds in the `.olean`. Lean's own differs from Lean's in each of 4 runs (34 bytes between two of them).

### 4. A thread that outlives the file: `ProofWidgets.Demos.RefreshComponent` (1)

`#html countToTen` starts a thread that says `counted 0` after a second; whether it is heard depends on how long the rest of the file takes (wean is slower). Lean says it too when the file ends with `run_cmd IO.sleep 1500`. Without that line both say nothing here, with it both say `counted`:

```lean
import Lean
open Lean Elab Command
run_cmd do
  discard <| (BaseIO.asTask (prio := .dedicated) do
    IO.sleep 1000
    dbg_trace "counted"
    return () : BaseIO _)
run_cmd IO.sleep 1500
```

### 5. Lean's program crashes, wean's runs: `lake exe unused_transitive_imports ImportGraph.Imports` (1)

Lean: exit 139, for any argument and for none. wean: `uncaught exception: object file '…/ImportGraph/Imports.olean' of module ImportGraph.Imports does not exist`, exit 1; that file is in neither build. For `ImportGraph.Tools`, which is built, wean's program says `ImportGraph.Tools: []`, exit 0. The smallest, as `Main.lean` of a `lean_exe` with `supportInterpreter = true`:

```lean
module
public meta import Lean.CoreM
open Lean
public meta def main : IO Unit := do
  initSearchPath (← findSysroot)
  unsafe withImportModules #[{module := `Init}] {} (trustLevel := 1024) fun _ => pure ()
  IO.println "imported"
```

Lean: segmentation fault, exit 139. wean: `imported`, exit 0. Without the two `meta` Lean says `imported` too. In the package's program gdb stops at a null reference in `lean_st_ref_set`, called by `Lean.initSearchPath`. It looks as if the state of a module that is only imported as `meta` is not initialized in Lean's native program; that was not followed further.

## Time

wean takes 183 to 196 s to make a program that imports Lean (`graph`, `unused_transitive_imports`, the one above), Lean about 1 s; `ImportGraphTest.Dot` takes 189 s against 19 s.

## The box

4 processors, 16 GB, no swap, `RUNNERS=4`; setup and checks 22 minutes, the part 36. The packages were cloned beforehand at the revisions of `packages.txt`. All steps of the note worked as written, but for the locale (2). `part.sh` leaves the `*.tsv.part.part` files behind.
