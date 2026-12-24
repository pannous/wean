# A file's tasks on several cores  

A study with a prototype (`probes/parallel/prototype.patch`, against commit 398fd2e80). wean's runtime runs one task at a time; the prototype runs each stack on a core of its own over the one shared memory.  

**Judgement: the design holds, but it belongs in a later release, not in the next one.** It brings nearly the whole gain that Lean has, for about nothing in the counts of one stack. But of the faults met on the way, one could have changed a number under the kernel's hands without any sign, and the check that finds such faults has not run yet. The conditions stand under "Before it is released".  

## What was measured  

On a shared Mac with 10 cores under a load of 17 to 20, so waiting times are only good beside each other, and Lean's own were three times those of a quiet machine at times. "Before" is the released package, "wean n" the prototype with `LEAN_NUM_THREADS=n`.  

| file | what | before | wean 1 | wean 2 | wean 4 | wean 8 | Lean |  
|---|---|---|---|---|---|---|---|  
| `Init/Data/List/Lemmas` | waiting, s | 8.9 | 10.4 | 6.1 | 4.0 | 3.9 | 3.4 |  
| | computing, s | 7.7 | 10.0 | 11.1 | 12.2 | 12.9 | 9.4 |  
| `Init/Data/BitVec/Lemmas` | waiting, s | 40.8 | 30.8 | 24.5 | 26.5 | 20.5, 22.7 | 18.3 |  
| | computing, s | 29.7 | 30.9 | 34.5 | 39.2 | 38.4, 39.1 | 26.9 |  
| | memory, MB | 835 | 978 | 1036 | 1052 | 1047 | 617 |  

- **Same results**: the `.olean` of both files had the same bytes in every run that wrote one, `BitVec/Lemmas` with 1, 2, 4 and 8 stacks, `List/Lemmas` with 1, 4 and 8, and they are Lean's. So has that of `cbv_aes` and `doLogicTests` with 8, the latter with the same messages too.  
- **The file that began this**, `BitVec/Lemmas`, was never measured on a quiet machine: that it comes near Lean's 5.9 s there is likely, not shown.  
- **Not every file gains**: `cbv_aes` took 14.5 s with one stack and 19.3 with 8, Lean 15.9 under the same load; `doLogicTests` 26.7 and 8.9, Lean 13.8.  
- **Price for one stack**, in instructions, before and with one stack: `import Lean` 9.0 and 10.2 G, `List/Lemmas` 63.5 and 77.1 G, `cbv_aes` 47.3 and 53.6 G: 13 to 21 % more. In cycles, which the load disturbs, it was 2 to 57 %. Lean takes 39 G for `List/Lemmas`.  
- **A part of that price has a known cause and a remedy**: counting an owner of a lasting object had become a call, and most of an environment lasts. With the test in place (it is in the patch) the steps below cost what they did before. How much of the 13 to 21 % is left is **unmeasured**: the command was not built again with it.  

One step in nanoseconds (`probes/parallel/Price.lean`), with that remedy:  

| step | before | prototype | Lean |  
|---|---|---|---|  
| an object made and freed | 3.2 | 3.2 | 4.3 |  
| an owner more and less, of one stack | 5.4 | 5.2 | 4.2 |  
| the same, of what lasts | 5.2 | 5.9 | 4.7 |  
| the same, of several stacks | 5.3 | 8.6 | 9.2 |  
| a reference read, of one stack | 9.2 | 9.1 | 4.7 |  
| a reference changed, of one stack | 7.4 | 9.6 | 3.9 |  
| a reference read, of several | 9.1 | 16.8 | 16.2 |  
| a reference changed, of several | 7.6 | 70 | 40 |  

The last row copies an array of 8 values each time, as Lean does: what several stacks may have is never changed in place.  

A program of tasks that make objects of their own (`Gain.lean`) took 2.3 s before with any number of tasks; on the prototype 2.6 s with 1, 1.4 with 2, 0.9 with 4, 0.6 to 0.7 with 8.  

`Shared.lean` lets 8 tasks change the same references, locks, thunks and promises; its output was Lean's in 210 of 210 runs after the last fault was mended, `Gain.lean`'s the same in 60 of 60, a program of one lock in 150 of 150. These runs were before the remedy for lasting objects.  

**Unmeasured**: a quiet machine; the command with the remedy; Lean's test folders as a whole; the language server; Linux and x86-64, whose memory order differs from ARM's; long runs, for memory that wanders between stacks; the check of owners (below).  

## The design  

**Words of one stack.** Each stack is already an instance of its own (`host/host.c`), so a global of the module is its own too. The host gives each instance `start.own`, the place of 4096 bytes in the shared memory; what is one stack's is found from there. For the first stack it is 0, so the words of all stay where they are, at fixed places.  

**Counts are Lean's** (`lean.h`, `object.cpp`): above zero for an object of one stack, zero for what lasts, below zero for what several may have. Only the last kind is counted by atomic instructions, in a call. An object becomes shared, with all it reaches, before another stack can see it: the function and value of a task, and what is put into a shared reference.  

**One lock for the order of work** (`schedulingAt`): the queue, what waits for a value, events, and the counts of stacks. Who waits sleeps on the word `changedAt`, which each change raises. As it reads that word before it looks, no change is missed; when all stacks have looked since the last change and nothing can come from outside, the program is at its end or stands for good.  

What is there, at which place (commit 82f55f4e7), and what it becomes:  

| part | now | becomes | cost for one stack |  
|---|---|---|---|  
| counts | `Memory.lean` 199–281: plain load and store | the sign says whose; atomics below zero only | none measured |  
| allocator | `Memory.lean` 25–110: one set of free lists, one top | lists for each stack, pieces of 1 MB from the common top under a lock; a freed block goes to who frees it | none measured; memory 17 to 26 % more in `BitVec/Lemmas` |  
| heartbeats | `Memory.lean` 34, 110, and the kernel's steps | words of the stack | none measured |  
| arguments of closures | `Backend/Layout.lean` 95, one buffer for all | behind `start.own` | in the 13 to 21 % |  
| scratch words | `Low.lean` 42–72; `Nat.lean` 38: a small number beside a large one | words of the stack | none measured |  
| `IO.Ref` | `Task.lean` 24–40 | shared ones by exchange, empty while a value is out | 9.6 for 7.4 ns to change one |  
| thunks | `Task.lean` 54 | who takes the function computes, others wait | a test for each value |  
| constants, initializers | `Backend/Emit.lean` 514, 668, 960, 1031: a plain flag | the flag is set and read atomically, after the value is marked lasting; two stacks may compute the same value | an atomic load for each use |  
| interpreter's tables | `Interpreter.lean` 186: one session | a session for each stack; `initialized` stays common, as a shared reference | tables are filled once a stack |  
| tasks, queue | `Task.lean` 101–520 | under the lock; a new stack when work waits and none is idle, up to `LEAN_NUM_THREADS` busy ones | a lock for each task |  
| events, `poll` | `Event.lean` 37–, and `Task.lean` 369 | one stack asks for all, for 2 ms at most, then looks at the list again | a pipe that wakes it does without the 2 ms |  
| locks, conditions | `Task.lean` 581–658 | compare and exchange, then sleep on `changedAt` | an atomic instruction |  
| host | `host.c` 79–82 `turn`, `running`; 299 `last_error` | no turn; both belong to the thread | none |  
| plugins | `host.c` 267 `load_plugin` | **refused** in the prototype once a second stack runs: each stack has to take up the new code before it calls it | open |  
| programs on wean's library | `--on` | **not supported** in the prototype: they fail when loaded | open |  
| the image of the library | `Image.lean` 43 sets the heap's end | has to do so under the lock of the memory's growth; it does not in the prototype | none |  

**The order of messages** does not come from the order of work: Lean's reporter walks the tree of snapshots as the file stands and waits for each. One file with messages was compared; more have to be.  

## The kernel's verdict  

A verdict may depend on the declaration, the environment and the limits only. Each check runs on one stack from beginning to end. Its tables, its counter and its scratch words are that stack's; what it reads from outside is shared or lasting, and that is never changed in place. So nothing another stack does can reach it, **if** nothing is common that should not be.  

That condition is what fails in practice. The runtime kept the small one of two numbers in one scratch word for all (`Nat.lean` 38) when it compared or added a small and a large one. The inventory made by reading had missed it; it showed only because the word next to it held the list of events, and a program hung. With two stacks in that place a comparison of numbers gives a wrong answer without any sign, and a kernel that compares literals by it may accept what is false.  

So these have to hold together:  

1. **No word at a fixed place without a reason**: the runtime's fixed places are declared in one list, each either of all, with its lock, or behind `own`; the build refuses any other.  
2. **The check of owners** (`isOwnerChecked` in the patch): a byte for each object says whose it is, and the first stack that counts another's unshared object ends the program. It is written and elaborates; **no program has run with it**. It sees counts, not reads.  
3. **A second look on one stack**: before a release the library's files are checked again from their `.olean` by the kernel's own program, which runs no tasks. A theorem that a race let through does not pass there.  

The third alone makes a release's own files sure, not what a user proves with it. Until 1 and 2 stand, one task at a time is the only sound default.  

## Faults the runs found  

- The scratch words of `Nat.lean`, above.  
- A stack woken late by a change it had seen already counted itself twice as waiting, so a running program was taken for one that stands. It now sleeps on until `changedAt` differs.  
- A stack that waits makes room for another task, but an idle one was not told (found by reading).  
- A recursive lock kept its last owner's number when free, so two could hold it (found by reading).  
- Counting what lasts had become a call.  

## The steps, in the order to land them  

Steps 1 to 4 leave one task at a time. Each keeps all comparisons as they are, and each is worth having alone.  

1. **Words of a stack**: `start.own` in the host and the backend, the list of fixed places, all scratch words behind `own`. Test: the comparisons, and that the build refuses an undeclared place. Two rounds of the seed, for the new runtime needs a backend that knows the word.  
2. **Counts with a sign**, marking for others, and the check of owners as a build of its own. Test: Lean's test folders with the check on, still one at a time, where each task's stack counts as another owner: this finds what is not marked without any race.  
3. **Shared references, thunks and constants** by atomic instructions. Test: `Shared.lean`.  
4. **Lists of free blocks for each stack**, a session of the interpreter for each. Test: memory and instructions of the files above.  
5. **No turn any more**: the lock of the order of work, sleeping on `changedAt`, one stack that polls, woken by a pipe. One task at a time stays the default. Test: `Shared.lean` and `Gain.lean` some hundred times; Lean's test folders with 1 and 8 stacks give the same answers.  
6. **Plugins, programs on the library, the language server** with several stacks. Test: `test/backend/{plugin,packages,compare}.sh`.  
7. **Several stacks by default.**  

## Before it is released  

- the build refuses fixed places that are not declared, and Lean's test folders pass with the check of owners, on ARM and x86-64;  
- the library is built with 8 stacks several times, has Lean's bytes each time, and passes the second look on one stack;  
- one stack pays at most 5 % more instructions than before;  
- step 6 is done.  

Steps 1 and 2 can go into the next release, for they change nothing that runs at once. The rest should wait for the one after.  
