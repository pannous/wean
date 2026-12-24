# Lean's IR to WebAssembly  

`wean/Backend/` turns a compiled Lean program into one WebAssembly module, and `wean/Runtime/` is what such a module runs on. Both are Lean files, so in the end they compile themselves.  

```
declarations of all modules (Lean.IR.Decl) → what `main` reaches → WebAssembly functions + static data → one .wasm
```

## The emitter  

- **Input**: `Lean.IR.Decl`, Lean's own last form: reference counts, boxes and joins are explicit in it. Each construct has one translation, the one that `LCNF/EmitC.lean` and `lean.h` give.  
- **The whole program at once**: a declaration is emitted only if `main` or an initializer reaches it.  
- **A constant is computed when it is first read** and lasts from then on (its count is 0). The program's start reads those with `[builtin_init]` and `[init]` and runs the initializers that only act: imports first, then as they stand in the file, whose places the files keep for every one of them (`declRangeExt`). What a `module` imports as `meta` alone does not start, for the compiler runs that in its own time.  
- **Numbers are judged for the target**: a small number is below 2^30 here (`smallLimit`), so that it means the same as a natural number and as an integer; whatever the `tagged` of a 64-bit run says, a larger literal is a lasting big number, which stays right where the IR counts nothing.  
- **No argument for what does not exist**: `void` and `erased` parameters are not passed; reading one gives `box(0)`.  
- **A closure's function takes the address of its arguments**, reads them all and calls on. As nothing runs between writing and reading, one fixed buffer serves every call.  
- **Control flow is structured**: a join point is a block whose end is its body; `case` is `if` or `br_table`; a call in tail position is `return_call`, so no chain of tail calls grows the stack.  
- **A small function has its body in the place of its calls** (`mostParts`, `smallOf` in `Backend/Emit.lean`), if it does not call itself and is not marked `@[noinline]`; in that body only functions of the runtime marked `@[inline]` are opened again. An engine takes at most 50000 locals in a function, so one that has `fullLocals` already keeps its calls.  
- **Text literals** are static data with the count 0, which marks a lasting object.  
- **External functions**: `@[extern "name"]` means the declaration with `@[export name]`, in the runtime or in Lean's own source. A name nobody provides is listed when building, and calling it stops the program with that name.  

## The runtime  

- **An instruction is a declaration**: `@[extern wasm inline "i32.load"] opaque load (address : Address) : BaseIO UInt32`. An `Address` is a `UInt32`, so runtime code is scalar code and has no counts of its own. `BaseIO` keeps loads and stores in order and costs nothing.  
- **What allocates, frees and counts may not allocate**: those functions are tail recursive over scalars, and the build refuses a box, constructor, closure or constant that they reach. Freeing keeps a list of what is still to be freed, no recursion.  
- **Objects are laid out as in `lean.h`** with pointers of `wordBytes`, 4 on wasm32, and `USize` of `usizeBytes`, 8 as in Lean's files: count, size, other, tag, then the fields. A pointer's last bit marks a small number in the upper 31.  
- **Memory** is linear and counted, as Lean's code expects; free blocks are listed by size. Counting an owner happens in place, only the end of an object is a call. A constructor of a known size gives its finished header to `wean_new_small`, which takes the first block of that size.  
- **The host** is `host/host.c`, a small C program on wasmtime's C library: it starts a program, keeps its stacks (`wean.switch(n)` goes on with stack n) and calls functions of C by their names (`c.read`, `c.open/2`): an `i32` is a place in the program's memory and becomes a pointer, an `i64` is a number or pointer of C as it is. A new function of C needs only its declaration in `wean/Runtime/System.lean`.  
- **Files, folders, locks, time and processes** are therefore the runtime's own, in Lean (`System`, `Error`, `File`, `Process`), after lean/src/runtime/io.cpp and process.cpp. Constants of C that differ between systems stand in one table for each system.  
- **Waiting**: who would wait for a file or a time enters an event and leaves the turn (`Event`, `Task`); when nothing else can run, `poll` waits for all events at once. What no event tells (a lock, the end of a process) is asked for again, with growing pauses.  
- **Tasks**: one runs at a time. A task waits in a queue, the oldest first, until somebody needs a value that is not there. Who waits runs the task it depends on right on its own stack if that is still in the queue; otherwise it keeps its stack and leaves the turn to another. A stack waits until a word of the memory has another value: the value of a task, the count of a lock. When none can go on, the program stops and says so. A promise that nobody can keep gives `none`.  
- **A stack** is an instance of the module on a thread of the host. All have the one memory, so nothing of the program is in a global: constants lie in the static data, and the first instance alone brings the data there. Where the heap begins and where the interpreter's tables are stands in the first words of the memory (`Landmark` in `Backend/Layout.lean`).  

## Programs that import Lean  

- **The library is `wean.wasm` itself**: it holds all of Lean's modules (`--whole`), exports their functions by number, and has an index beside it (`--library=<index>`, `Backend/Library.lean`): by name each exported function, each place in the table and the address of each constant; its modules, each with a fingerprint of its functions; where its data and its table end. Functions that serve one other alone (`_closed_`, `_lam_`, `_boxed`) are not exported, for wasmtime takes at most 1000000 for all types of imports and exports together (parameters, results and one more each); the library is at 658000.  
- **A program on it** (`--on=<index>`) holds its own modules. Code may be copied, places never: a small function of the library is opened in the program as everywhere, but a constant is where the library keeps it, and a function that the library has in the table is not entered again. Imports are numbered first but known last, so the module is written again until it asks for no other ones, which is the second time.  
- **One memory, one table**: the program's data stand behind the library's, its functions behind those in the table, in each stack. The interpreter's tables of the two are a chain. The program's `begin` calls the library's, so all of the library's modules start before those of the program, also ones that the program does not import: Lean's own programs start all of Lean likewise once they import one module of it (`emitInitFn`), and so list the same options and attributes.  
- **The stamp** is a hash of the library's code and data, and the name of the module that its programs import from. The host refuses a program with another library than its own (`host run --on <library> <program>`).  
- **After wean was made again** its modules stay as they are, for module files are the same between weans and Lean, so lake makes nothing again. A program that meets another library, or another wasmtime, is linked anew at its start: `wasm.sh link` writes the program as a script, whose comments between its command and the code are the rows of the modules and the options that it was made with. The host says so on standard error, calls `wasm.sh relink`, which puts the new program in the place of the old by a rename, and begins again. If a module's files are gone or are not those that the program was made of (their hash stands in the row), or the wean is gone, the program is refused and the message names the file to remove.  
- **Who is on it**: every program that imports a module of Lean, directly or not, also lake and Lean's tools beside wean. Others are whole in themselves and load no library, so that a small program starts at once. wean and the backend are whole.  
- **What the interpreter finds** of the program's own modules is what the program reaches; with `supportInterpreter` in the lakefile (`-rdynamic`) it is all of them. A function of the library is found by its name, and only for a declaration of no package, as in Lean's symbols; every other function by its module and name, so that a file's own definition is never taken for one of a plugin.  

## Plugins  

- **A plugin** is a library of modules that a running program loads: a precompiled module, a library that lake links (`-shared`), one that `--plugin` or `--load-dynlib` names. In its file stand the rows of the notes, a row `compiled <bytes of data>`, and behind that the code (`packPlugin` in `scripts/wasm.sh`). It is made on the library like a program (`--plugin`), and stays to the end of the program, as in Lean.  
- **Its places** are known when it is loaded: a `Place` in the emitter is a number, or an offset from one of two numbers that the plugin imports, where its data and its part of the table begin. The runtime takes the room for the data from the heap; the interpreter's tables of the plugin stand on top of the chain, their places relative to its part of the table.  
- **Between plugins**: a module has one owner. What a module of another plugin has is imported by the module's mark (its name and the fingerprint of its functions) and the key of the part, a constant's place as well; the host looks among all that was loaded before. A plugin that was made with another state of a module, or whose modules are partly there already, is refused, and the message names the module.  
- **Stacks**: each has an instance of every layer. One that waits while a plugin is loaded gets its instance when its turn comes (`take_layers` in `host/host.c`), in the same order as all others, so the places in the table are the same.  
- **Initializers** are functions of the plugin, by the names and phases of Lean's (`emitInitFn`): each runs once, those of its imports first, and ends with the first error. To load alone runs none.  
- **Lake** is in no program but `lake`, so `libLake_shared` is a plugin with code, made with wean. Who was made with one of its modules gets it loaded, as the system does for C's Lean (`bringsOfLean` in `Runtime/Library.lean`).  
- **After wean was made again** a plugin is linked anew when it is loaded, as a program is when it starts.  
- A library without code, from a list of notes alone, has its modules interpreted. `test/backend/plugin.sh` compares with Lean.  

## What Lean's elaborator needs beside its own code  

- **The interpreter** finds compiled functions by name: a table of names and functions, and the IR of what the program did not reach.  
- **Module files** are images of 64-bit memory (`Runtime/LongForm.lean`). `Region.lean` makes their objects into ours in one pass, for each object stands after those it points to; `Compact.lean` writes them in Lean's own order. A map leads from each place on one side to the other, also for the regions a file points into. The extended form holds functions too, by their numbers in the program's table, and is read only by the program that wrote it.  
- **The sign of a number from a file**: a small negative integer lies there as its 32 bits, which may as well be a natural number. Such a number is marked `Sign.either` and has its other meaning behind its limb; who computes with it as an integer takes that one (`Runtime/Int.lean`).  
- **Heartbeats** are of two kinds, as in Lean. The kernel's limit counts its own steps, each type asked for, head reduced and pair compared (`beat` in `Kernel/Check.lean`, Lean's `check_system`), and what was done before does not count; `probes/kernel/heartbeats.lean` prints the least limit a theorem takes, for both kernels. All others are allocations, which a task counts from 0. What the interpreter and the walks over terms make for themselves, tables above all, is not counted (`uncounted`, `Seen` in `Runtime/Terms/Shared.lean`), so that a limit ends the same programs.  
- **To see who allocates**: with `isTraced` in `Runtime/Memory.lean` a program that sets its heartbeats to `lastBeat - n` ends at the n-th object from there, and the way to it is shown.  
- **libuv's part**: timers, TCP, UDP, names, signals and the machine's data are Lean over the calls of the system (`Runtime/Uv/`), with one list of events (`Runtime/Event.lean`).  

## No C  

- **Modules by their names**: wean's own have the first part `wean` (`wean.Runtime.Memory`), so a package may have any of its own beside them, `Runtime.Memory` too; only modules below `wean` are refused in a package. What the command has beside Lean's library and the runtime, as `Certificates`, the library shows to no program, which may have others of these names. The backend (`Backend/Names.lean`) takes a module from the folder that its note names, the runtime from the folder `--runtime`, and any other from the first folder of the search path that has its file; Lean's search takes the first that has the first part of the name.  
- **What makes wean**: its own `lean` and its own backend, two WebAssembly programs that made themselves. `wean-programs.lock` names their release; `scripts/wasm.sh build` fetches them, and lets the backend translate a newer source of itself. `scripts/wasm.sh seed` repeats the round until the bytes stay the same and publishes them. `host/host.c` is the only C. From Lean's own toolchain come the module files of its library, `cadical`, `leantar` and `llvm-ar`.  
- **Lake**: `lean -c` writes a note in place of C (`Runtime/Note.lean`): the module, its initializer, the folder of its files, a hash. Compiled, the note is still that note; a library is its notes in one file; an executable is what the backend makes of the modules that the notes name. `clang` and `leanc` beside wean's `lean` are `scripts/wasm.sh link`.  
- **C that a package brings** is compiled by the package's own build, never by wean. The linker puts all of it into one shared library beside the program or library (`<output>.foreign`); a program has its functions as imports of the module `c:<library>`, interpreted code finds them by name (`Runtime/Foreign.lean`, the host's `wean.call`). Functions on whole numbers and floats can be called, at most eight of each kind (`Backend/Foreign.lean`). A function on objects is refused where it is called, for wean's objects lie otherwise than `lean.h` says; C that calls Lean's runtime is refused by the linker, which names what it lacks. `test/backend/foreign.sh` compares with Lean.  
- **leanmake** is Lean's own script; its rules name the archiver beside wean's `lean`, for the Mac's own drops notes from an archive.  
- **The library is mapped, not read**: Lean maps its module files; ours are made for 64 bits, so their objects have to be made anew. `scripts/wasm.sh wean` does that once for the whole library (`wean/Image.lean`), and every program beside wean's `lean` maps the one file `library.image` at the address it was made for, at the upper end of the memory (`Runtime/Image.lean`). A module whose file has another size or time than the image knows, and every module of a package, is read itself (`takeRegion`). `import Lean` takes 0.85 s, as Lean's own; the heap has the 2.7 GB below the image.  
- **Memory given back**: what was read from a module's file may be freed only by a function that holds nothing of it, not even an empty array: Lean's compiler moves a plain `let` past the freeing, and drops references after it. A function that is not inlined reads and copies, its caller frees (`headAndRegion` in `Backend/Main.lean`).  
- **The interpreter counts no owners of code**: the environment holds the declarations and the session its symbols, so both are lent by their places (`walkAt`, `callSymbolAt` in `Runtime/Interpreter.lean`: the same functions, declared once more with an address in place of an object). `Session.walk` goes along one line of a body and gives the place where it goes on, so a jump needs no stack. A call finds its symbol by the place of the name. `probes/interpret/calls.lean` measures it.  
- **Two widths**: addresses have 32 bits, `USize` and `ISize` 64, as everywhere Lean's files were made: `System.Platform.numBits` is 64 for programs and proofs alike. An `i64` that becomes an address loses its upper half only where the number was checked or is known to be an index within an array.  
- **A number typed as always small** (below 2^63) may be an object here, from 2^30 on. Such an object is made once and lasts, for nothing counts it.  
- **`@[inline]` on a function of the runtime** puts its body in place of the call in the emitted code, however large. In that body all calls stay calls.  

## Measure  

Lean's programs in `lean/tests/compile*`: how many give the output that Lean expects.  

## The kernel's speed  

The checker asks in Lean's order and counts Lean's steps; what may differ is the cost of a term made, found and forgotten.  

- **A search needs no key**: `Table.slotWhere` takes a hash and a condition, so no pair is made to look one up.  
- **A form is made only where the term is new** (`makeInline`): where its kind is known, as for an application, its parts are hashed and compared before anything is allocated.  
- **A walk skips what it cannot change** (`touched` in `replaced`), and remembers only parts of more than `mostRemade` parts. Each term knows its `size` for that.  
- **The levels of a head are filled in once** (`leveledOnce`), in the values of definitions and in the rules of recursors.  
- **Continuations must not be shared by branches in a specialized walk**: Lean's compiler makes closures of them, which cost more than the call that was saved. The names ending in `_lam_` in the `.wasm` show it.  
- To measure: instructions retired with and without `-Ddebug.skipKernelTC=true`, on both sides. Lean's kernel has no names in a sample of its own program.  
