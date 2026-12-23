# package: batteries plausible Qq Cli LeanSearchClient aesop importGraph proofwidgets, part 1 of 1

Commit 0e930f8, Linux x86_64, 674 of 674 files, 2026-12-23 22:34:38.

```
    671 alike
      3 left-out
```

## Programs that import Lean and end otherwise than before

None found. "Before" is 475a61d (for the lake folders 853ac9c). `wasm.sh` made these programs on wean's library, and each ends as in the results of that time and as Lean's own, with the exception of the crash below, which is Lean's:

- packages: `runLinter` of Batteries, `graph` and `unused_transitive_imports` of importGraph
- lake folders: `pkg/frontend` (two programs), `pkg/user_attr_app`, `pkg/exe_private_lean_import`; their scripts were run again under both sides, and what was said is the same but for the order of parallel builds
- the 26 files of `tests/compile` and `tests/compile_bench` that import Lean or Lake, run besides the two jobs: 22 alike, 4 left out that Lean's suite does not compile either
- `test/backend/foreign.sh`: `9 alike`

24 programs of a few lines, written for this run, gave three differences from Lean that these tests do not show. The first and third were also tried on a 475a61d built on this box and are the same there. For the second only the neighbour without Lean was, and it is the same there; the attempt with `import Lean` ran out of memory.

### 1. A program that imports modules of Lean, but not `Lean.Environment`, does not start Lean

```lean
import Lean.Data.Options
def main : IO Unit := do
  IO.println s!"{(← Lean.getOptionDecls).contains `pp.explicit} {(← Lean.getOptionDecls).contains `maxRecDepth}"
```

Lean: `true true`. wean: `false false`, with and without `supportInterpreter`. With this line it is the end that differs:

```lean
register_option pp.all : Nat := { defValue := 7 }
```

Lean: `uncaught exception: Invalid option declaration `pp.all`: Option already exists`, exit 1. wean: the program runs, exit 0.

The cause, by reading: Lean calls `lean_initialize`, which starts all of Lean's modules, for a module that uses any module of `Lean` (`usesModuleFrom env `Lean`, `lean/src/Lean/Compiler/LCNF/EmitC.lean:1026`). wean does so only if `Lean.Environment` is among the imports (`holdsBuiltins`, `wean/Backend/Main.lean`). With `import Lean.Environment` both register the same 674 options, so TODO.md's remark that such a program "sees more than with Lean" did not show for options, nor for the 187 attributes with `import Lean.Attributes`.

### 2. `builtin_initialize` runs before `initialize`, whatever their order in the file (known, TODO.md)

```lean
initialize IO.println "one"
builtin_initialize IO.println "two"
def main : IO Unit := IO.println "main"
```

Lean: `one two main`. wean: `two one main`. The same with `import Lean`.

### 3. What goes to a file by stdout is written at once

```lean
import Lean
def main (a : List String) : IO UInt32 := do
  (← IO.getStdout).putStr "no newline"
  IO.eprintln s!"err {a}"
  IO.Process.exit 7
```

With `>file 2>&1`, Lean: `err []`, then `no newline`, as C keeps stdout back until the end. wean: `no newlineerr []`. The exit is the same. Only the order of the two streams in one file differs.

A panic in a compiled program also prints a backtrace with Lean on Linux and none with wean; the message is the same.

## Making a program that imports Lean

By `lake build` of the program alone, its modules built already, three times each on the quiet box; the median, and the size of the program:

| program | imports | wean | Lean |
|---|---|---|---|
| hello, no Lean | nothing | 0.63 s, 313 KB | 0.35 s, 4.5 MB |
| two values printed | `Lean` | 1.33 s, 25 KB | 0.75 s, 122 MB |
| `Init` imported, as below | `Lean.CoreM` | 1.33 s, 30 KB | 0.55 s, 81 MB |
| JSON printed | `Lean.Data.Json` | 0.76 s, 499 KB | 0.96 s, 122 MB |
| `unused_transitive_imports` | `Lean`, importGraph | 2.0 s, 672 KB | 1.2 s, 234 MB |
| `graph` | `Lean`, Cli, importGraph | 5.7 s, 5.6 MB | 1.3 s, 236 MB |
| a call of Lake's command line | `Lake.CLI.Main` | 26.7 s, 36 MB | 1.4 s, 245 MB |
| `runLinter` of Batteries | `Lean`, `Lake`, Batteries | 31.8 s, 44 MB | 1.3 s, 248 MB |

- Before, the same small `Init` program took 188 s (475a61d, this kind of box, a build of Lean's beside it). A program with `import Lean` made by 475a61d in this run was 397 MB and took 271 s, with two other builds beside it.
- Programs that import Lake are what is left of the slow ones: Lake is not in wean's library, so each holds and compiles all of Lake that it needs.
- Starting: the program that prints two values takes 0.116 s, Lean's 0.038 s; without Lean both take 0.004 s.
- The size of wean's counts only the program's own file: it needs wean's `wean.cwasm` (641 MB) to run, as Lean's static program needs nothing. After wean was made again with the same bytes, a program made before still ran.

## The causes

No `WORST`, no module not made, none that differs. 671 alike and 3 left out, as in the run of 475a61d. The 3:

1. `lake exe unused_transitive_imports ImportGraph.Tools`: Lean's program crashes, exit 139; wean's says `ImportGraph.Tools: []`, exit 0. The smallest, as `Main.lean` of a `lean_exe` with `supportInterpreter = true`, run again here three times on each side with the same answers:

   ```lean
   module
   public meta import Lean.CoreM
   open Lean
   public meta def main : IO Unit := do
     initSearchPath (← findSysroot)
     unsafe withImportModules #[{module := `Init}] {} (trustLevel := 1024) fun _ => pure ()
     IO.println "imported"
   ```

   Lean: exit 139. wean: `imported`, exit 0.
2. `AesopTest.Stats`: measured times are in the file; both make it.
3. `ProofWidgets.Demos.RefreshComponent`: a thread outlives the file; both make it.

## The box

`nproc` 4, 16087 MB, no swap, `RUNNERS=3`; setup and checks 20 minutes, the part 14, with wean and lake made anew in it. Other work ran beside the part on free processors: the files of `tests/compile`, the small programs, the build of 475a61d. The packages were cloned, and Lean's side of them built, before the part began, by the commands of `packages.sh`. One link of 475a61d was killed for lack of memory, after the parts had ended. The network refused `reservoir.lean-lang.org`. Every step of the note worked as written.
