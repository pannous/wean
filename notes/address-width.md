# 32 or 64 bits for addresses  

**`lean` and all that stands on it has addresses of 64 bits, any other program of 32.** A package may ask for 64, and a whole wean of 32 can be made (`--narrow`). The emitter, the runtime and the host serve both from one source.  

## Which program has which  

| | width | who decides |  
|---|---|---|  
| `lean`, `lake`, `leanchecker`, `leanir`, `leanc`, the backend that links, the image of the library | 64, the wean's | `scripts/wasm.sh wean`; with `--narrow` 32 |  
| a module that a running `lean` loads compiled: `precompileModules`, `--plugin`, `--load-dynlib` | the wean's | it comes into `lean`'s own memory |  
| a program that imports Lean | the wean's | Lean's compiled library is in `lean`, once, and the program is linked on it |  
| any other program | 32 | |  
| one whose package asks | 64 | `-m64` among what is given to the linker |  

**How a package asks**: with the word that C's compilers have for it.  

```toml
[[lean_exe]]
name = "large"
moreLinkArgs = ["-m64"]
```

Lean's own lake gives that to its `clang`, for which it is what it does anyway, on each system that Lean runs on: the file stays one for both. It may stand at a program, a library or the whole package, and lake makes the program anew when it changes. `-m32` asks for the narrow width in the same way; C's linker refuses it, so only a package that is wean's alone can say it. By hand it is `scripts/wasm.sh make --wide <file.lean>`.  

**Against its wish**: a program that imports Lean takes the width of the wean that it is linked on. If it asked for the other one, the link says so on the error channel, with the reason, and lake shows it.  

**Who sees which it is**: the backend. It knows what a program imports, and with that whether it goes on the library. So the script gives it both runtimes, the one for what is asked (`--runtime`) and the one of the library (`--runtime-on`), and gets the width as an answer.  

**One wean, one package.** Lean's module files, the image, the index and the programs are there once. What makes narrow programs is only the narrow runtime, elaborated, beside the wide one: the backend writes both widths from the width as a value.  

**`--narrow`** makes a whole wean of 32 bits beside the default one, in `data/lean/narrow`, and `scripts/wasm.sh package --narrow` its package `…-narrow`: a fifth faster, two thirds of the memory, and it can be built with 9 GB instead of 12. A name that says no width is the default one's. The seed is narrow too, so that any machine can start.  

**A library that another wean made**, of the other width as well, is linked anew when `lean` loads it, once, as after each new wean: so a package that was built by a narrow wean goes on with a wide one. Two weans of two widths that take turns at one package link its libraries anew each time.  

## What it costs  
With 32 bits Wasmtime reserves all 4 GB and leaves the check of each access to the processor. With 64 it compares each address with the memory's size in code. `lean` itself, narrow and wide, made of the same sources (Linux x86_64 with 4 processors, Wasmtime 51, the lowest of three runs each in turn; `notes/cloud/results/address-width.md`):  

| | narrow | wide | wide / narrow |  
|---|---|---|---|  
| `Init/Data/BitVec/Lemmas.lean` | 37.5 s, 318 MB | 45.3 s, 421 MB | 1.21, 1.32 |  
| `Init/Data/List/Lemmas.lean` | 12.3 s, 169 MB | 14.6 s, 218 MB | 1.19, 1.29 |  
| `import Lean` alone | 0.86 s, 123 MB | 1.05 s, 158 MB | 1.22, 1.28 |  
| `import Mathlib` alone, no `module` | out of memory | 12.5 s, 6273 MB | |  

The memory is the program's own at its peak; the mapped files, code and library, come to it. Small programs may gain, for a number of 64 bits needs no object and small natural numbers reach further: trees built and counted take 1.19 of narrow, a sort 0.80, a red-black tree 0.88.  

**Where the fifth goes**: a little under half of it is the check of each address, 8 % of wide's time, measured with the same program compiled without any. The rest is spread over all that touches objects, first where new memory is taken and where counts of cold objects are read: they are larger, so more of them have to be fetched.  

What was tried and gains nothing: a memory that has its largest size from the start, so that Wasmtime compares with a constant.  

## What it gives  
- 16 GB instead of 4: `import Mathlib` in a plain file, which has every part of each module read, takes 6.3 GB, and `exact?` on it 7.9 GB.  
- The layout is that of Lean's own module files: no form of their own is made of them, neither when a file is read nor when one is written.  
- Numbers that Lean's compiler takes for small are small.  

## Both widths from one source  
The width is a closed choice, `narrow` or `wide`.  

- **The emitter** takes the width as a value (`Target` in `wean/Backend/Layout.lean`), for a program of one width can write programs of the other. What an address is, how it is loaded, stored and computed with is asked of `wean/Backend/Address.lean`, and where fields lie of `Layout.lean`; `i32` is written only where a number has 32 bits with either width. Such are places in the table of functions, tags, counts of owners, truth values and numbers of type `UInt32`.  
- **The runtime** is compiled for one width: `Address` and the layout are its constants, so nothing is decided while a program runs. Its source is the same for both but for one word in `wean/Runtime/Width.lean`, in whose place `scripts/runtime.sh` puts the width that it is given. Where the widths need two forms, `by_width a b` takes one when the code is elaborated. The type tells what is meant: an `Address` is a place, a size or a value; a `UInt32` has 32 bits with either width. With narrow addresses the two are one type, so only a compilation for wide finds where they are mixed up.  
- **The wide layout is that of `lean.h` on a 64-bit machine**, field by field, so that Lean's module files hold objects as they are. Small natural numbers have 63 bits, small integers 32 as in Lean, a `UInt32` needs no object, and the literals that Lean's compiler judges for 64 bits are judged right without a rule of ours. A big number is GMP's: the count of its limbs has the sign.  
- **The count has 32 bits, and what waits is linked by it**: an object that is to be freed, or to be marked as lasting, holds the next one in its count, for the rest of the header is still asked. Places are multiples of 8, so 32 bits name 32 GB; marking needs one bit to tell a link from a count. So a wide memory has at most 16 GB (`mostPages` in `wean/Backend/Wasm.lean`). More would take three of the bits that say an object's size, which are always zero.  
- **Module files** in the wide form are moved once, not converted (`moveRegion` in `wean/Runtime/Region.lean`): a file is read to its place whole, and each pointer in it moved by as much as the file is. No map is needed from one side to the other, for an object of a region is as far from its beginning as in the file. An image of a library is such files, moved to the place where they are mapped. A package may have an image of its own (`notes/package-image.md`): what no image has is the program's own memory, 5.8 of the 6.3 GB that a plain `import Mathlib` takes. Lean maps these files where their pointers are right already, a place far above 16 GB.  
- **The host** makes pointers of the places that a program gives to C. With narrow addresses the type tells them from C's numbers; with wide ones both have 64 bits, so the import's name says which arguments are places: `c.read@2`. The memory has a declared upper bound, as each shared memory must, and the host reserves that much of its addresses. For programs of either width it asks the system for large pages, for objects lie all over the memory: a twentieth of the time.  
- **The check of an address** is a comparison with the memory's size and a jump that is never taken. The host leaves out Wasmtime's mask against speculative loads: it would guard the host's secrets from a program, which may call any function of C anyway.  
- **A library and the programs on it have one width.** The library's stamp says which, and so does the type of what the runtime allocates; a program that meets the other is refused or linked anew. An image has another mark for each width.  

What holds at each step: the narrow programs are byte for byte those from before, and the tests give the same answers in both widths.  

The tests in `test/backend` ask the default wean, and with `--narrow` as their first argument the narrow one (`programs.sh`). They expect the same of both. `test/backend/widths.sh` asks a program of each kind above how wide its addresses are.  

## A new wean takes the place of the old one whole  

`scripts/wasm.sh wean` makes everything in a folder beside the one that is there: a host, `lean`, the index, the backend, the image, lake and the tools. When all is whole the folder gets the name. Until then the wean before runs as it did, for nothing of it is touched, its host neither: each wean has its own (`lib/wean/host`), and the tree's (`data/host/host`) runs only the seed. The programs find each other from their own place, so the folder may be moved, and a package is a copy of it.  

What is to come: more than 16 GB.  
