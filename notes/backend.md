# Lean's IR to WebAssembly  

`wean/Backend/` turns a compiled Lean program into one WebAssembly module, and `wean/Runtime/` is what such a module runs on. Both are Lean files, so in the end they compile themselves.  

```
declarations of all modules (Lean.IR.Decl) → what `main` reaches → WebAssembly functions + static data → one .wasm
```

## The emitter  

- **Input**: `Lean.IR.Decl`, Lean's own last form: reference counts, boxes and joins are explicit in it. Each construct has one translation, the one that `LCNF/EmitC.lean` and `lean.h` give.  
- **The whole program at once**: a declaration is emitted only if `main` or an initializer reaches it.  
- **A constant is computed when it is first read** and lasts from then on (its count is 0). The program's start reads those with `[builtin_init]` and `[init]` and runs the initializers that only act: imports first, in the attributes' own order. The files keep no other order of declarations.  
- **Numbers are judged for the target**: a small `Nat` has 31 bits here, whatever the `tagged` of a 64-bit run says; a larger literal is a lasting big number, which stays right where the IR counts nothing.  
- **No argument for what does not exist**: `void` and `erased` parameters are not passed; reading one gives `box(0)`.  
- **A closure's function takes the address of its arguments**, reads them all and calls on. As nothing runs between writing and reading, one fixed buffer serves every call.  
- **Control flow is structured**: a join point is a block whose end is its body; `case` is `if` or `br_table`; a call in tail position is `return_call`, so no chain of tail calls grows the stack.  
- **Text literals** are static data with the count 0, which marks a lasting object.  
- **External functions**: `@[extern "name"]` means the declaration with `@[export name]`, in the runtime or in Lean's own source. A name nobody provides is listed when building, and calling it stops the program with that name.  

## The runtime  

- **An instruction is a declaration**: `@[extern wasm inline "i32.load"] opaque load (address : Address) : BaseIO UInt32`. An `Address` is a `USize`, so runtime code is scalar code and has no counts of its own. `BaseIO` keeps loads and stores in order and costs nothing.  
- **What allocates, frees and counts may not allocate**: those functions are tail recursive over scalars, and the build refuses a box, constructor, closure or constant that they reach. Freeing keeps a list of what is still to be freed, no recursion.  
- **Objects are laid out as in `lean.h`** with pointers and `USize` of `wordBytes`, 4 on wasm32: count, size, other, tag, then the fields. A pointer's last bit marks a small number in the upper 31.  
- **Memory** is linear and counted, as Lean's code expects; free blocks are listed by size.  
- **The host** is WASI: files, clock, random bytes, arguments. A task runs when it is made; one that depends on an unresolved promise waits for it, and waiting for what nothing can resolve stops the program and says so.  

## What Lean's elaborator needs beside its own code  

- **The interpreter** finds compiled functions by name: a table of names and functions, and the IR of what the program did not reach.  
- **`.olean` files** are images of 64-bit memory. `wean/Runtime/Region.lean` makes their objects into ours in one pass while it reads them, for each object stands after those it points to. A negative `Int` lies there as a natural number just below 2^63 and is read as that number.  

## Measure  

Lean's programs in `lean/tests/compile*`: how many give the output that Lean expects.  
