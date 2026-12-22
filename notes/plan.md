# Plan: from wap's seed to Lean 4  

Pinned: Lean 4.34.1 (`lean/`), its kernel is `lean/src/kernel/*.cpp`. "Lean" below means that version; later ones change the kernel (complete level comparison and more eta are announced from 4.36 on), and moving the pin is a step of its own.  

## How the kernels differ  

wap's kernel is close in theory (dependent functions, imax, proof irrelevance, inductive families, quotients, eta for structures), and different in its algorithm. Lean's conversion is incomplete, so where wap decides *more*, it accepts what Lean refuses: the worst bug here. The algorithm has to be Lean's, step by step, not merely an equivalent theory.  

| | wap | Lean 4.34.1 |  
|---|---|---|  
| Universe levels | decided exactly, by cases on parameters | `is_equivalent` compares normal forms, `is_geq` is syntactic: both incomplete |  
| Constructor's result | computed, then compared | must already be `I params indices`, no computing |  
| Occurrences of the type | checked while computing | checked in the source first: same parameters and levels everywhere |  
| Nested types | unfolded in place | copied to auxiliary types, translated back, checked again; recursors `I.rec_1`… |  
| Large elimination, K | same idea | a Prop with no constructor: any universe; with one: each field in Prop or itself an argument of the result; mutual ones: Prop only. K: a Prop, not mutual, one constructor without fields |  
| Unfolding | the later declaration first | reducibility hints: abbreviations first, then the greater height, opaque hints last; equal heads compare arguments first, failures are remembered; a stuck projection is tried before the other side unfolds; theorems unfold, `opaque` ones never |  
| Eta for structures | fields counted from 1 | one constructor, no indices, not recursive; a recursor's argument is expanded only outside Prop |  
| Projections | no indices | any type with one constructor, indices allowed, Prop restricted by dependence |  
| Nat | shortcuts proved by theorems, some missing | `succ` and 14 binary operations by name (not `log2`), limits on size and exponent are errors |  
| Strings | their own literal | unfold to `String.ofList` of characters |  
| Quotients | own names | `Quot`, `.mk`, `.lift`, `.ind`, after a check of `Eq`'s shape |  
| Budgets | 10M steps, then "gave up" | none when replaying (the oracle's way); the frontend sets heartbeats and a recursion limit |  
| Levels as built | plain | `max` and `imax` simplify when substituted, not when read; normal forms depend on the order of names |  
| Shortcuts | | a closed term against `Bool.true` is computed first; `eagerReduce`; theorem types must be propositions; the prefix `_nested` is reserved |  
| Missing in wap | | opaque, unsafe, partial, mutual definitions, hierarchical names, `reduceBool`/`reduceNat` |  

## What stays and what goes  

- **Stays**: the seed chain, big naturals, the shape of terms (locally nameless, hashed), the test and job-slot scripts.  
- **Stays until it is replaced**: wap's syntax, elaborator, emitter, collector, native host and `wap/kernel`, because the compiler's own source needs them on every step.  
- **Goes, with the last source that uses it**: wap's sugar, provers, certificates, promises, wiki, library and samples.  

The new kernel is a folder of its own, `/kernel`, in wap's language. Changing `wap/kernel` in place would break the self-compile at every step where the two theories differ. It shares ideas with it, no files: wap's names are flat texts, its constants places in a log, its big numbers decimal.  

### Designed in from the first day  

- **Three outcomes**: accepted, refused, *gave up* (stack, memory, a form not supported yet, like `reduceBool` before step 2). Giving up never counts as agreeing with Lean, and is printed as such.  
- **Terms are numbers** into a store of columns, each distinct term once, so equality is comparing two ints and every cache is keyed by an int. `Init`'s export is hundreds of MB, and wasm's 32-bit heap holds about 2 GB live. Binder names and binder info are kept for showing and are no part of a term's identity.  
- **Two lifetimes**: what a declaration states stays; what checking it makes, caches too, goes when it is done. The file is read as a stream.  
- **Depth**: loops along applications, binders and lets, as Lean has them, and a counted depth that gives up before the stack traps.  
- **Nothing derived is believed**: recursors, their rules, counts and flags are computed and compared with the file's.  
- **One module of big naturals**, binary, which step 2's runtime uses too.  

## Order of the steps  

**1. Kernel**, a checker of lean4export files (format 3.1). It comes first because each verdict is comparable, one declaration at a time.  
   1. Reader: names, levels, terms, declarations; anything unknown is refused with its line.  
   2. Levels, instantiation, typing, conversion.  
   3. Inductive types and the recursors made from them, compared with the exported ones; then nested ones, quotients, literals.  
   4. `Init.Prelude`, then all of `Init`, `Std`, `Lean`. Time and memory count from here.  

   *Oracle*: a Lean program (tests only, `test/kernel/oracle.sh`), built by 4.34.1, that reads the same file and gives each declaration to Lean's own kernel. The arena's own expectations are for later kernels and count for nothing here. It judges three kinds of files: real modules; the kernel arena's small ones, good and bad; and real ones with a mutation (a swapped argument, level or index), which look for "wean accepts, Lean refuses".  

**2. Lean's compiled form to WebAssembly** (notes/backend.md): an emitter and a runtime of wean's own, written in Lean, from Lean's intermediate representation to one module with counted objects in linear memory. Tactics, macros and elaborators are Lean programs that run while a file is read, so the elaborator needs this step. First one small function, all the way to its output; then the C++ functions behind `@[extern]`, about 900 names in `src/`.  

**3. Parser**: Lean's tokens and `Syntax` trees, extensible while a file is read; `Init`'s own `syntax` and `macro_rules` need it from the first page.  

**4. Elaborator and compiler front.**  

**5. The compiler's own source to Lean syntax**, piece by piece, starting with `/kernel`: small, without effects, and first to be checked by itself.  

Step 2 stands before the parser because compatibility forces it: a Lean file may define its own syntax, macros, tactics and commands as Lean programs over `Lean.Elab`, and `Init` does so early. So wean must *run* Lean code before it can elaborate the second half of `Init`, and must offer the same `Lean.Elab` interface.  

## Both routes for steps 3 and 4  

Lean's parser, elaborator and compiler front are 1217 files of Lean. They are among the files to compile, and any tactic imports them. Two routes lead there, and both are taken:  

- **Lean's own files, translated**: wean's backend (`wean/Backend`) turns what Lean's compiler makes of them into WebAssembly, on wean's runtime (`wean/Runtime`) and host (`host/host.c`). The first translation descends from the installed Lean, later ones from wean itself. Its origin is recorded, wean's kernel checks every declaration, and wean rebuilds `src/Lean` from source until nothing changes; then the first translation is dropped. Until that day wean is not called self-hosted.  
- **Written anew** in wean's language (`parser/`): it reads a file without running any Lean program, takes a file's `syntax`, `notation` and `macro` lines as grammar, and refuses aloud where a program would decide. It is independent, so each route checks the other, and it is where extensions beyond Lean can grow.  

## Measure  

`scripts/progress.sh` prints how many files parse, elaborate and run alike; `notes/progress.md` keeps the latest, with the kernel's own count (declarations with Lean's verdict) while the three are zero.  
