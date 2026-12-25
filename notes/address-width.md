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
