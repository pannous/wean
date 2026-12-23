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
