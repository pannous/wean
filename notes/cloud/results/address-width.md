# Addresses of 64 bits beside those of 32  

Job `notes/cloud/jobs/address-width.md`, begun at f8b55c9db, on the branch `results/address-width`. Lean 4.34.1, Wasmtime 51.0.2, Linux x86_64, 4 processors, 15 GB. All five steps are done: `lean` and `lake` run with addresses of 64 bits and answer as narrow does in every test that was run.  

## The steps  

| step | state | minutes of the box | disk in use after it |  
|---|---|---|---|  
| setup (toolchain, seed, Lean, wasmtime, `wasm.sh wean`, `wasm.sh lake`) | all answers as the note says | 13.4, of these `wean` 11.2 | 20 GB (9 before) |  
| 1. one place for an address, the width a value | done, narrow byte for byte the same | build 4.8, `wean` and `lake` 3.5 | 21 GB |  
| 2. `make --wide`, the runtime, `lean/tests/compile` | done | builds 1.0 to 3.8 each, tests 1.0 | 24 GB |  
| 3. library, `lean`, `lake` | done | seeds again for the changed host 7.1, `wean --wide` 3.6, `lake --wide` 0.4 | 26 GB |  
| 4. measured | done | 5 for a round of three runs | 26 GB |  
| 5. module files moved, not converted | done with step 2, for it is less than to convert them would have been | – | – |  

## Tests, wide beside narrow  

| what | files | wide | narrow, same sources |  
|---|---|---|---|  
| `lean/tests/compile`, `compile_bench` | 102 | 97 alike, 5 left out as in Lean's suite | 97 alike, 5 left out (before any change) |  
| `lean/tests/elab`, a tenth | 313 | 312 alike, 1 differs | 312 alike, 1 differs, the same |  
| `lean/tests/elab`, all | 3133 | 3126 alike, 5 differ, 2 over 20 s | these 7: the same 5 differ, the same 2 over 20 s |  
| `lean/tests/elab_fail`, `elab_bench`, `server_interactive` | 517 | 507 alike, 6 left out, 4 over 20 s | these 4: over 20 s too |  
| the 6 over 20 s, with 200 s | 6 | 6 alike | – |  
| `lean/src/Init`, each module's files against Lean's bytes | 648 | 644 the same bytes, 4 the same content | these 4: the same content |  
| `lean/tests/pkg`, by wean's lake | 40 | 37 alike, 3 left out | 37 alike, 3 left out |  
| `test/backend/elab` | 13 | 13 alike | 13 alike |  
| `test/backend/width.sh` (new): numbers around 2^31, 2^32, 2^63, 2^64, 6 GB of arrays, what is of one width refused for the other | – | right | right |  

**No difference between the widths is left** in what was run. The five of `tests/elab` that differ from Lean's output do so by the box, in both widths: no IPv6 (`async_udp_sockets`, `async_tcp_server_client`), no name for 8.8.8.8 (`async_dns`), the user is root and may read all (`file_not_found`), no OpenSSL in wean (`openssl`).  

"Alike" is as `test/backend/compare.sh` has it: the output that Lean expects, or for a module the same bytes as Lean's own files. The full runs were made before the last fix, that of a plugin's width; after it the packages, `width.sh` and a 29th of `tests/elab` with `test/backend/elab` (108 files, all alike in both widths) ran again.  

## `lean`, narrow against wide  

Both made of the same sources, nothing else on the box, three runs each in turn, the lowest. Lean's own once, for comparison; it uses several threads.  

| | narrow | wide | wide / narrow | Lean's own |  
|---|---|---|---|---|  
| `Init/Data/BitVec/Lemmas.lean`, seconds | 32.98 | 40.31 | 1.22 | 12.41 |  
| … peak memory, MB | 718 | 950 | 1.32 | 744 |  
| … of that the program's own, MB | 402 | 546 | 1.36 | |  
| `Init/Data/List/Lemmas.lean`, seconds | 10.35 | 12.72 | 1.23 | 3.19 |  
| … peak memory, MB | 512 | 659 | 1.29 | 387 |  
| … of that the program's own, MB | 204 | 269 | 1.32 | |  
| `import Lean` alone, seconds | 0.71 | 0.87 | 1.23 | 0.63 |  
| … peak memory, MB | 1340 | 1787 | 1.33 | 1559 |  
| … of that the program's own, MB | 117 | 151 | 1.29 | |  

All runs, seconds: BitVec narrow 32.98, 34.11, 34.73, wide 40.31, 41.40, 43.89; List narrow 10.35, 10.56, 10.72, wide 12.72, 12.89, 13.14; import narrow 0.71, 0.74, 0.76, wide 0.87, 0.87, 0.88. An earlier round of three with the same code gave 1.22, 1.24 and 1.14. The peak counts the pages of `wean.cwasm` and the library's image too, which are files that the system maps and may hold as it likes: the earlier round had 160 MB less of them in wide. So the program's own memory is given apart (`RssAnon`, one run). The `.olean` of both modules is the same from narrow, wide and Lean.  

| small programs, seconds of the processor, the lowest of five | narrow | wide | wide, with Wasmtime's mask |  
|---|---|---|---|  
| `binarytrees` 18 | 0.57 | 0.68 | 0.72 |  
| `qsort` 200 | 0.55 | 0.44 | 0.49 |  
| `rbmap` 1000000 | 0.43 | 0.38 | 0.48 |  

| sizes, bytes | narrow | wide |  
|---|---|---|  
| `wean.wasm` | 342,663,980 | 381,539,332 |  
| `wean.cwasm` | 642,712,544 | 758,488,432 |  
| `library.image` | 1,540,785,400 | 2,128,245,320 |  
| `lake.wasm` | 13,580,419 | 15,245,107 |  
| hello, `.wasm` | 161,351 | 174,677 |  
| hello, `.cwasm` | 316,240 | 363,128 |  

| build | narrow | wide |  
|---|---|---|  
| `wasm.sh wean`, the seeds there | 194 and 198 s, 10.1 GB at the peak | 216 and 227 s, 10.3 GB |  
| `wasm.sh lake` | 18 s | 22 s |  
| the first `wasm.sh wean` of a new box, before any change | 673 s | – |  

## The narrow programs  

sha256 before any change (`f8b55c9db`) and with the last sources:  

| | before | with the last sources |  
|---|---|---|  
| hello | `2b6d3009f9e39d722b14329f8e2f8c2fdbeb2c311da7bca2d60cfdc9b48c6a97` | `2ec85d9c69dd15803a95026cbe80965ff2857d9884239dbfe2ddd7beb4b50d5d` |  
| append | `e63ec7d1d7e1d218919ad071f3398b3242840854153ba66b0c3164323e8f374f` | `5a8a2a88b7506242066e423d861bccc8cd6ae9d7bc33e053213922fff3dac710` |  
| array_test | `92170a966bf887df570345dfc52355d06e77b44e312dc4f80b17a77861e7b2f1` | `f8d0c898d63fdfe773fcb5f638373030601d4a4565c25ab6a2ae070992392145` |  
| map_big | `e0da7085ed82a19916e9d51d5b324465065c44d6e34eea26ce16d059767ea339` | `15650a7c238e7f2abd781db2aa2bb69f2e2560ef9c6c04e17f0e978cf121b332` |  
| overflow1 | `d39510e67cca571c6c833f53770f3ff0ad592f9d899791357d43a2a077d500d6` | `78c790d1667c87a85f17d09f7247c92e1bf307ef652c7bdb39b5419802d6bf75` |  
| expr | `fc8095e207c619e1d46b047041ff07a59beb1e864e3cdb72731057e99fb6b05e` | `592ff5becf57e27a797fb0fb0c04f56abbccb5a0cae3773894532b6b3da6aed0` |  
| wean (`program_Command.wasm`) | `9f8d2ae67b476118f16bbb6e13896d62afeb5036b5ced3258e1ea58718169298` | `2481df8fad18c0560dab36c9caab14355b4c9583d21031443f02473d76966967` |  
| lake | `a35004cd8c8e313eca2baeea6e94128c7bd07837291ba0d577dc60dbbcfdb19b` | `92d3dad12ce1d77ccc5060760eaa76517e638eb805249e8823d09f0e94059b11` |  
| leanchecker | `eb5ba0fc34d8bd56fd886331e78296ee209170987ca70539962e7f5dac26b38d` | `1bbd3f735e0b841539f9e62380e1b78762dcf47bb469905c7fc70187a66a50c0` |  
| Image | `16e86fe8298857e9ecaf1a925b4ce0b43296af54d1560856d3d8201ae6a45fc2` | `ae87b4cfcd97d8fa3cab8aba0c05832bb28330a1b40271bebd3de5a92e0b4243` |  
| CompileModule | `6b2df7bc72ed88089053dd52f7ef0b26d118af55ba4d74c55bda6a2005ab5491` | `8f794b31294bdac4336bce531f65fff669de503edc6e2582d4917bbc4c933f29` |  

1. **The emitter alone changes no byte.** With the new backend and the runtime's modules from before (elaborated from `f8b55c9db`), hello, `append`, `array_test`, `map_big`, `overflow1`, `expr`, `lake` and `wean` with its index are the same files.  
2. **The runtime's own source changed**, and with it the bytes of every program. Compared function by function, without the numbers of locals and functions and the places of constants:  
   - hello: 747 functions, all with the same instructions but `first`, which writes the stamp made of the code's hash.  
   - `wean`: of 749,195 functions 18 differ. Five have the same instructions in another order, for Lean's compiler orders the captured variables of a join point by their fresh names, which any edit shifts. One is `first`. Twelve have another length: `newTable`, and `shareQuick` and `newCompactor`, which have it in place of the call (the count of a table is set to zero explicitly); `freeRegion` (a region's size is rounded up); `longWordOf` (one constant fewer); and `Note.read`, `rowsFrom`, `Library.read`, `takeLibrary` with three of their constants (the width of a plugin). `takeRegion` and `acrossRegions` are now `makeRegion`, `headOf` and `acrossByMaps`.  
   - The numbers and places themselves shift where a module was edited or something new stands before.  
3. `libleancpp.a` is a file of Lean's toolchain, which nothing here makes: fdcc2c28ec7f… before and after.  

4. **From the locked seeds to here**: a fresh clone of this branch, begun with the programs that `wean-programs.lock` names, builds both widths (`wasm.sh build --wide`, 670 s) and makes the same hello in each, byte for byte. Its backend, compiled by itself once more, is the one of this tree (482056924f88…), which a wide backend had written.  

## What did not go as designed  

1. **A link does not fit into the count.** The runtime links what waits to be freed or marked by the 32 bits of the count, since the rest of the header is still needed. Wide places are therefore stored there divided by 8, one bit less when marking. That bounds the memory at 16 GB, so "no limit that matters" of the note does not hold yet. Three more bits (128 GB) are free in the bytes an object says, which are multiples of 8.  
2. **Wasmtime's mask against speculative loads is off** (`enable_heap_access_spectre_mitigation`, host/host.c). **This is a decision to look at**: it concerns narrow programs' configuration too, though their code has no such mask. The mask guards a host's secrets from code that it does not trust; a program of wean may call any function of C through the host, so it guards nothing here. If wean is ever to run untrusted programs in a sandbox, it has to be on again.  
3. **An `i64` no longer tells a place from a number of C.** The import's name does: `c.read@2`. The emitter takes it from the declared type (`Runtime.Address`).  
4. **A shared memory has to be reserved as large as it may grow**, else it stops at 4 GB. The host now reserves 16 GB of addresses for each program, narrow ones too; it takes no memory. Machine code made by a host with another reservation is refused, so `wasm.sh` compiles the seed's programs again when the host has changed (7 minutes, once).  
5. **A memory of fixed size**, by which Wasmtime compares with a constant, gained nothing on `lean` (12.50 s against 12.95 s, within the spread) and was left out.  
6. **The backend stays narrow** and writes wide programs. With a wide library it runs in the place of the narrow wean if that is there, for its own image of Lean's files; without it, it reads them.  
7. Faults of the first tries, each found by a test: a `return` within an `if` in `intOf` (both widths); a promise that nobody keeps was linked over its own header; the table for equal objects began with a count that nobody had set, as `newConstructor` clears the last 8 bytes only; a plugin's row for its width was unknown to its reader (`lean/tests/pkg/user_plugin`); `build --wide` made the backend itself wide, which refuses the narrow image that it should read.  

## Found besides  

**Narrow, before any change too: what a program reads of a `CompactedRegion` is wrong.** `newRegion` (`wean/Runtime/Region.lean`) writes the fields as words of 4 bytes where Lean's structure has `USize`. Wide answers as Lean. Left as it is, since narrow was to stay the same:  

```lean
import Lean
open Lean
#eval show IO Unit from do
  let (_, r) ← readModuleData "A.olean"
  IO.println s!"{r.size} {r.isMemoryMapped} {r.filePath}"
```

Lean: `4648 true A.olean`; wide: `4648 false A.olean`, as it read the file; narrow: `(interpreter) incomplete case`.  

## Open points  

- `lean` is slower than narrow by a little more than a fifth, and needs about a third more memory of its own. The check of each address and pointers of twice the size share that; which part each has is not measured.  
- `library.image` is 587 MB larger than the narrow one, for it is Lean's files as they are.  
- Not tried in wide: `test/backend/{plugin,foreign,certificates,packages}.sh`, which have no option for the width; `lean/tests/lake`; the areas Std and Lean of the library; Mathlib; a Mac or ARM.  
- The seeds that `wean-programs.lock` names are the old ones; nothing was published. A new box makes the backend anew from them, as said above, until `wasm.sh seed` is run.  
- `wasm.sh library`, `seed`, `kernel`, `package` and `publish` refuse `--wide`.  
- A program of more than 16 GB ends with `out of memory`. A machine that refuses to overcommit (`vm.overcommit_memory=2`) was not tried.  
- The next: the four scripts above with `--wide`; then Mathlib in wide, which is what the width is for; then which width `wean` is published in.  

## The box  

`nproc` 4, 15 GB of memory, no swap; `zstd` was missing and came by `apt-get install zstd` (5 s). The seed's 404 for Linux is as the note says. Two memory-heavy runs at once do not fit: compiling `wean.wasm` takes 10 GB, and tests that import Lean before there is a wide library hold all of Lean each, of which the system once ended one.  
