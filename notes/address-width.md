# 32 or 64 bits for addresses  

Wasmtime has 64-bit memories. The host would only have to allow them; the layout of objects, the emitter and the runtime are written for addresses of 4 bytes (`wean/Backend/Layout.lean`; about 1,370 lines in 49 files name an address or a 32-bit number, not all of them would change).  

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

- **The emitter** takes the width as a value, for a program of one width can write programs of the other. What an address is, how it is loaded, stored, added and compared, and where fields lie are asked of the width in one place, never written as `i32` where a pointer is meant. Places in the table of functions, and the numbers of type `UInt32`, stay 32 bits in both.  
- **The runtime** is compiled for one width: `Address` and the layout are its constants, so nothing is decided while a program runs. Its source is the same for both.  
- **The wide layout is that of `lean.h` on a 64-bit machine**, field by field, so that Lean's module files hold objects as they are. Small numbers have 63 bits, a `UInt32` needs no object, and the literals that Lean's compiler judges for 64 bits are judged right without a rule of ours.  
- **Module files** in the wide form are moved once, not converted: a file names absolute addresses of Lean's choosing. An image of a library is such files moved to the place where they are mapped.  
- **The host** passes addresses of 64 bits to C, and the memory has a declared upper bound, as each shared memory must.  
- **A library and the programs on it have one width.** A program that meets a library of the other says so.  

What holds at each step: the narrow programs are byte for byte those from before, and the tests give the same answers in both widths.  

The order: the emitter and a program that says hello; the runtime with `test/backend`; Lean's library and `lean`; time and memory of `lean` against narrow; the image without conversion; Mathlib.  
