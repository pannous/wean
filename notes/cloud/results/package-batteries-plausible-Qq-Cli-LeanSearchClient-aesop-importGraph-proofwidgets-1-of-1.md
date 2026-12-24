# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit 192fcab, Linux x86_64, 674 of 674 files, 2026-12-24 11:11:24.

```
    671 alike
      3 left-out
```

## The causes

No `WORST`, no module that was not made, none that differs. The builds of all 8 packages end alike, as do `lake lint` and `lake exe graph` with its `.dot`. The 3 rows left out:

- `lake exe unused_transitive_imports ImportGraph.Tools`: Lean's own program crashes (exit 139). wean's prints `ImportGraph.Tools: []`, exit 0.
- `AesopTest.Stats` holds measured times, and in `ProofWidgets.Demos.RefreshComponent` a thread speaks after a second (`packages.txt`). Both sides make both modules.

### A program whose `main` is `meta`

Two files, each a `lean_exe` with `supportInterpreter = true`, run by both on this commit:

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

Lean: exit 139. wean: `3`, exit 0. The row that is left out crashes with the same exit: a fault of Lean's, not of wean's.

## The box

`nproc` 4, 16087 MB, `RUNNERS=3`; 17 minutes for the part, about 30 for the setup and its checks, 18 of them `scripts/wasm.sh wean`. The checks of section 2 answered as written. The setup was cut off once, by a time limit of the caller, in `scripts/wasm.sh wean`; started again it went on to its end. Every step of `notes/cloud/compare.md` worked as written.
