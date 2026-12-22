# Lean's IR to WebAssembly  

`wean/Backend/` turns a compiled Lean program into one WebAssembly module, and `wean/Runtime/` is what such a module runs on. Both are Lean files, so in the end they compile themselves.  

```
declarations of all modules (Lean.IR.Decl) → what `main` reaches → WebAssembly functions + static data → one .wasm
```

## The emitter  

- **Input**: `Lean.IR.Decl`, Lean's own last form: reference counts, boxes and joins are explicit in it. Each construct has one translation, the one that `LCNF/EmitC.lean` and `lean.h` give.  
- **The whole program at once**: a declaration is emitted only if `main` or an initializer reaches it. Constants are computed at the start, in the order of modules and declarations; initializers that only act run for every module that is imported.  
- **Control flow is structured**: a join point is a block whose end is its body; `case` is `if` or `br_table`; a call in tail position is `return_call`, so no chain of tail calls grows the stack.  
- **Text literals** are static data with the count 0, which marks a lasting object.  
- **External functions**: `@[extern "name"]` means the declaration with `@[export name]`, in the runtime or in Lean's own source. A name nobody provides is listed when building, and calling it stops the program with that name.  

## The runtime  

- **An instruction is a declaration**: `@[extern wasm inline "i32.load"] opaque load (at : Address) : BaseIO UInt32`. An `Address` is a `UInt32`, so runtime code is scalar code and has no counts of its own. `BaseIO` keeps loads and stores in order and costs nothing.  
- **Objects are laid out as in `lean.h`** with 4-byte pointers and `USize`: count, size, other, tag, then the fields. A pointer's last bit marks a small number in the upper 31.  
- **Memory** is linear and counted, as Lean's code expects; free blocks are listed by size.  
- **The host** is WASI: files, clock, random bytes, arguments. A task runs when it is made.  

## Measure  

Lean's programs in `lean/tests/compile*`: how many give the output that Lean expects.  
