# 32 or 64 bits for addresses  

A program of wean has addresses of 32 bits or, with `--wide`, of 64 (`scripts/wasm.sh make --wide`). The emitter, the runtime and the host serve both from one source.  

## What it costs  
With 32 bits Wasmtime reserves all 4 GB and leaves the check of each access to the processor. With 64 it checks each access in code. Trees of objects as wean's heap has them, built and counted up (`probes/width/trees.py`, `time.py`; Wasmtime 49, this Mac, the lowest of five runs, other work beside it):  

| time against 32 bits | addresses and pointers of 64 bits | addresses of 64, pointers kept in 4 bytes |  
|---|---|---|  
| tree in the cache, summed | 1.47 | 1.50 |  
| 8 million objects, summed | 1.50 | 1.46 |  
| 16 million objects, built | 1.27 | 1.17 |  

These programs do nothing but go from object to object, so a real one should lose less. How much `lean` loses is not measured.  

## What it gives  
- Pointers of 8 bytes: no limit that matters, and the layout can be that of Lean's own module files. They hold absolute addresses of Lean's choosing, so each file has to be moved once to a place within our memory; after that it can be mapped.  
- Pointers of 4 bytes as address / 4: 16 GB, and objects as small as now. Module files still have to be converted.  

## Both widths from one source  
The width is a closed choice, `narrow` or `wide`, given to `scripts/wasm.sh` as an option. `lean` itself is meant to become wide, programs that need no more stay narrow.  

- **The emitter** takes the width as a value (`Target` in `wean/Backend/Layout.lean`), for a program of one width can write programs of the other. What an address is, how it is loaded, stored and computed with is asked of `wean/Backend/Address.lean`, and where fields lie of `Layout.lean`; `i32` is written only where a number has 32 bits with either width. Such are places in the table of functions, tags, counts of owners, truth values and numbers of type `UInt32`.  
- **The runtime** is compiled for one width: `Address` and the layout are its constants, so nothing is decided while a program runs. Its source is the same for both but for one word in `wean/Runtime/Width.lean`, which `scripts/runtime.sh --wide` replaces. Where the widths need two forms, `by_width a b` takes one when the code is elaborated. The type tells what is meant: an `Address` is a place, a size or a value; a `UInt32` has 32 bits with either width. With narrow addresses the two are one type, so only a compilation for wide finds where they are mixed up.  
- **The wide layout is that of `lean.h` on a 64-bit machine**, field by field, so that Lean's module files hold objects as they are. Small natural numbers have 63 bits, small integers 32 as in Lean, a `UInt32` needs no object, and the literals that Lean's compiler judges for 64 bits are judged right without a rule of ours. A big number is GMP's: the count of its limbs has the sign.  
- **The count has 32 bits, and what waits is linked by it**: an object that is to be freed, or to be marked as lasting, holds the next one in its count, for the rest of the header is still asked. Places are multiples of 8, so 32 bits name 32 GB; marking needs one bit to tell a link from a count. So a wide memory has at most 16 GB (`mostPages` in `wean/Backend/Wasm.lean`). More would take three of the bits that say an object's size, which are always zero.  
- **Module files** in the wide form are moved once, not converted (`moveRegion` in `wean/Runtime/Region.lean`): a file is read to its place whole, and each pointer in it moved by as much as the file is. No map is needed from one side to the other, for an object of a region is as far from its beginning as in the file. An image of a library is such files, moved to the place where they are mapped.  
- **The host** makes pointers of the places that a program gives to C. With narrow addresses the type tells them from C's numbers; with wide ones both have 64 bits, so the import's name says which arguments are places: `c.read@2`. The memory has a declared upper bound, as each shared memory must, and the host reserves that much of its addresses.  
- **The check of an address** is a comparison with the memory's size and a jump that is never taken. The host leaves out Wasmtime's mask against speculative loads: it would guard the host's secrets from a program, which may call any function of C anyway.  
- **A library and the programs on it have one width.** The library's stamp says which, and so does the type of what the runtime allocates; a program that meets the other says so. An image has another mark for each width.  

What holds at each step: the narrow programs are byte for byte those from before, and the tests give the same answers in both widths.  

The order: the emitter and a program that says hello; the runtime with `test/backend`; Lean's library and `lean`; time and memory of `lean` against narrow; the image without conversion; Mathlib.  
