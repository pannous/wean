# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1  

Commit 1fa255a, Linux x86_64, 674 of 674 files, 2026-12-23 23:38:14.  

```
    671 alike
      3 left-out
```

## The causes  

No `WORST`, no module that was not made, none that differs. The builds of all 8 packages end alike, as do `lake lint` and `lake exe graph` with its `.dot`. One of the 3 rows left out hides a fault of wean:  

### 1. wean's program stops where Lean's runs: a function of C from a module that is imported by `meta import` (1)  

The row is `lake exe unused_transitive_imports ImportGraph.Tools`. It is left out because Lean's own program crashes (exit 139), but wean's now stops with `nobody provides Lean.profileit`, exit 1; at 475a61d it ran to its end (`ImportGraph.Tools: []`, exit 0). The crash of Lean is not the point: the same happens where Lean answers. The smallest, as `Main.lean` of a `lean_exe` with `supportInterpreter = true`:  

```lean
module
public meta import Lean.Expr
public meta def main : IO Unit := IO.println (Lean.Expr.instantiate1 (.bvar 0) (.sort .zero)).isSort
```

Lean: `true`, exit 0. wean: `nobody provides Lean.Level.mkData`, exit 1.  

The function of the row itself, on which Lean crashes too:  

```lean
module
public meta import Lean.Util.Profile
open Lean
public meta def main : IO Unit := IO.println (profileit "x" {} fun _ => 3)
```

Lean: exit 139. wean: `nobody provides Lean.profileit`, exit 1, with and without `supportInterpreter`. With `public import` and `public def main` both print `3`.  

With `public meta import`, `Lean.Name.isPrefixOf` of `Lean.Data.Name` and `Lean.Json.compress` of `Lean.Data.Json` run alike.  

Read from the code, not tried by a build of the commit before: since 2095248 `main` in `wean/Backend/Main.lean` leaves what is imported for the compiler alone out of `asked`. So `holdsAll` is false here, `imported` lacks these modules, and `parts` takes none of the `runtimeParts` that provide their functions, though `present` still brings the modules into the program and `main` calls them.  

### 2. Left out by `packages.txt` (2)  

`AesopTest.Stats` holds measured times, and in `ProofWidgets.Demos.RefreshComponent` a thread speaks after a second. Both sides make both modules.  

## The box  

4 processors, 16 GB of memory, 4 runners; the setup and the checks took about 18 minutes, 15 of them `scripts/wasm.sh wean`, the part about 14. All checks of section 2 answered as written, and every step worked as written. The network refused reservoir.lean-lang.org (403) twice during the part; both sides' builds ended with exit 0.  
