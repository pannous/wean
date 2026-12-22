# Handover  

State for whoever picks up the work; delete it once taken up.  

## Next steps, in order  
1. Parser: read `import Lean` to its end: `data/runs/read.sh data/runs/lean.lean` through `scripts/job-slot.sh`. The last run stopped at 2209 of about 2356 modules, at `implicitBinderF` in `lean/src/Lean/Elab/Deriving/Util.lean:17`; that alias and `getId.modifyBase` in a macro are repaired since (`probes/parser/named.lean`, `probes/parser/both.lean`). `named.lean` is read whole, but its trees are not compared with Lean's: with cold imports it takes over the 60 s of `test/parser/compare.sh` (`COMPARE_SECONDS`).  
2. Kernel in Lean (`wean/Kernel/`): Init.Prelude takes 20 s because an array of the store is copied whole when `make` adds a term. `/usr/bin/lldb -b -s data/lean/l.txt -- data/lean/bin/kernel data/oracle/Init.Prelude.ndjson` stops at copies of more than 20000 items; if that shows too little, `dbgTraceIfShared` in `declare`, `check`, `make`. Then the arena and `data/crafted` again, then `data/mutants` and `data/twins`; very deep terms against the 8 MB stack; `test/kernel/loop.sh` with `wean/`.  
3. Kernel in wap: `type_by_kind` in `kernel/check.wap` does not refuse numerals over 128 MB, as Lean does; `cheap_recursor` is always `no` and can go; numbers of forgotten terms are given out again.  
4. Backend: `wean/Backend/Emit.lean`, `Main.lean`, `wean/Runtime/`, until `probes/ir/fib.lean` prints `6765`. Design in `notes/backend.md`, details below. Check a file with `LEAN_PATH=data/lean/check lean -R wean -o data/lean/check/Backend/<Name>.olean wean/Backend/<Name>.lean`.  
5. `notes/progress.md`: Init 642 of 648 trees alike before the repair of `open … in`; kernel over Init, parts 1 and 2 of 12: 30539 and 24635 alike, none wrongly accepted.  

## Cloud  
Routine `trig_01UrrRrgcfL94XaszE6vbLbT`, started by RemoteTrigger `run` with `{"text": "parts: <job> <n>/<m> <areas>; …"}`, at most 6 boxes at once. Nothing notifies: `git ls-remote origin 'refs/heads/results/*'`. Take a results file into main, then delete its branch.  

| Box | Work |  
|---|---|  
| cse_018XoawoXzSQ9nCfPotC1WvV | kernel 2–12/12 Init |  
| cse_018XoawnoV5LWNMnNEfiJa81 | parser 1–2/2 Std |  
| cse_018XoawmQqH64vgQAr2aFePL | kernel 1–6/12 Std Lean |  
| cse_018XoawmGv2Wy9JW2AcgrYey | kernel 7–12/12 Std Lean |  
| cse_018XoawjbFJ17ijZ8ArH9Jte | parser 1–4/4 Lean, with the repair of `open … in` |  

Already in main: `results/kernel-Init-1-of-12`, `results/parser-Init-1-of-2` and `2-of-2`. To start afterwards: parser over `tests/elab`, the 6 files of Init that differed, `twins` (24 parts).  

## The emitter's details  
- **Parts**: a queue of `body name | constant name | entry name | missing name | start`, each given its index on demand; imports first. `calleeOf name` is a function, an import or a pattern (`Backend/Pattern.lean`). Declarations without parameters or with an init attribute are constants. A function whose body only forwards its parameters to an inline pattern is that pattern. Signatures and borrow flags are compared loudly.  
- **Values**: float f64, float32 f32, uint64 i64, everything else i32; struct and union are refused.  
- **Objects**: header of 8 bytes (count i32 at 0, size u16 at 4, other u8 at 6, tag u8 at 7); constructor fields from 8; closure: function at 8, arity u16 at 12, fixed u16 at 14, values from 16; text: size, capacity, length at 8, 12, 16, bytes from 20, tag 249; big number: tag 250, other = sign, limb count at 8, limbs from 12.  
- **Memory**: runtime block at 16, arguments of a closure's call at 2064 (the fixed ones are copied just before them), static data from 4096; global 0 is the heap's start; each constant has a value global and a ready global.  
- **Code**: a body is a `loop` (the self tail call) and `unreachable`; `code depth labels body acc`, a label's distance is depth − 1 − its level; `case` is an `if` or a `br_table` in nested blocks; `jmp` pushes all values, then sets them in reverse; `ap` writes its arguments to the buffer and calls `lean_apply(function, count)`, which consumes both.  
- **Start**: per module, imports first, the `[builtin_init]` then the `[init]` declarations; modules with `irPhases == .comptime` are left out. `EST.Out`: ok is tag 0, error tag 1.  
- **Runtime**: compiled by `lean -o` directly, since Lake would emit C and fail at the `wasm` externs. Names the emitter calls: `lean_inc`, `lean_dec` with `_ref` and `_n`, `lean_del_object`, `lean_alloc_ctor`, `lean_alloc_closure`, `lean_apply`, `lean_mark_persistent`, `lean_box_*`, `lean_unbox_*`, `lean_init_value`, `wean_arguments`, `wean_finish`, `wean_missing`.  
