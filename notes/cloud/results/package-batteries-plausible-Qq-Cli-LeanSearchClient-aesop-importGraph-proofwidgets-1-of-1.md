# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit e4f0a3f, Linux x86_64, 674 of 674 files, 2026-12-24 02:14:42.

```
    671 alike
      3 left-out
```

## The causes

No `WORST`, no module that was not made, none that differs. The builds of all 8 packages end alike, as do `lake lint` and `lake exe graph` with its `.dot`. The 3 rows left out:

- `lake exe unused_transitive_imports ImportGraph.Tools`: Lean's own program crashes (exit 139). wean's prints `ImportGraph.Tools: []`, exit 0.
- `AesopTest.Stats` holds measured times, and in `ProofWidgets.Demos.RefreshComponent` a thread speaks after a second (`packages.txt`). Both sides make both modules.

### A program whose `main` is `meta`

The two smallest files for `nobody provides …` with `public meta import`, each a `lean_exe` with `supportInterpreter = true`:

```lean
module
public meta import Lean.Expr
public meta def main : IO Unit := IO.println (Lean.Expr.instantiate1 (.bvar 0) (.sort .zero)).isSort
```

Lean and wean: `true`, exit 0.

```lean
module
public meta import Lean.Util.Profile
open Lean
public meta def main : IO Unit := IO.println (profileit "x" {} fun _ => 3)
```

Lean: exit 139. wean: `3`, exit 0. This is the crash of the row that is left out: a fault of Lean's, not of wean's.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 23 minutes for the part, 27 for the setup and its checks, 23 of them `scripts/wasm.sh wean`. All checks of section 2 answered as written, and every step of `notes/cloud/compare.md` worked as written.
