# Foolproof certificates  

The other certificates rest on trust in someone: the holder of a private key, or people of good will ([benevolent-trust.md](benevolent-trust.md)). This kind assumes that the sender lies, knows this program well and gains by a false proof.  

**A signature is no help against that**, not even one with a private key: it says who claims something, not that it is so. So this kind has no key, neither shared nor private. **The certificate carries the proof, and the reader's own kernel checks it.**  

```bash
certificates seal  <file> --theorem <name> <module>               # the sender: the theorem, its proof and all it rests on, as text
scripts/certificates.sh prove <file> --theorem <name> <module>    # the reader: does it prove what my own module states?
```
The reader writes the statement into a module of their own, with `sorry` for the proof. No option makes `prove` trust a signature. `--proven-as` names the theorem if it has another name in the file.  

| status | answer |  
|---|---|  
| 0 | proven: every checker says so |  
| 1 | not proven |  
| 2 | the question was put wrongly |  
| 3 | undecided: one came to a limit or to no end, and none says no. Whoever needs a yes or a no takes it for a no |  
| 4 | one says yes and one says no, so one of them is wrong: nothing is proven, and the file is worth a report |  

## Who judges  

Each checker is a process of its own, and all get the same copy of the file, so the sender cannot exchange it in between. `certificates prove` asks the kernel it was built with; `--kernel <program>` adds another build of it, `--also <checker>` any program that takes the file and ends with 0 if it holds. `scripts/certificates.sh prove` builds the program by wean and by Lean and asks both.  

wean's kernel is written after Lean's, so that both give the same verdict. The two catch slips in the writing of one of them, not a mistake in the rules they share. Both read the file and compare the statement by the same source, `wean/Certificates/Proof.lean`.  

## Limits  

`--seconds` (600) and `--megabytes` (4096) hold for each process; it is ended when it goes beyond them. The memory is counted from outside, with what the system has compressed or put on the disk. A Mac takes a second or two to say that, so there a process can go beyond the limit for some seconds. A file larger than the memory is not read. If the one who asked is killed, a watcher beside each judge ends it, with all that it has started; only the copy of the file stays, in the system's folder for temporary files. A checker given by `--also` that starts a process in a session or a process group of its own (a shell with job control does so for each command) gets out of both. The limits depend on the machine: near them two readers can get different answers, never proven and not proven.  

## Small files  

A proof brings its whole library along: a line with `omega` takes 17 MB. `seal … --known Init` leaves out what the module `Init` has with its imports, and the same proof takes 33 KB. The reader says `--known Init` too, and what is left out is then taken from **their own** library. So that library is trusted: its theorems are not proven again. It never comes from the sender, and without the reader's word such a file is undecided. A declaration in the file cannot replace one of the library.  

## What `prove` does  

1. It reads text, line by line, never a module file of the sender: a module file is mapped into memory as it is and may hold what no kernel has seen.  
2. It begins with an empty environment, or with what the reader's own library has of the modules they name by `--known`. Each declaration goes through the kernel, down to `Nat`. Numbers have to follow one another, so nothing is stated a second time with another meaning. What the file says about recursors is not read: the kernel makes them.  
3. The proof may rest on `propext`, `Quot.sound` and `Classical.choice`, on nothing else.  
4. The statement is compared with the reader's, constant by constant, down to the axioms and inductive types: types, values, constructors. The same goes for the three axioms and for everything the kernel knows by its name, such as `Nat.mul`. This is the kind "written out": no hash is trusted.  

## Attacks  

| attack | answer |  
|---|---|  
| signing without checking; a stolen key | there is no key |  
| `sorry`, an axiom of one's own, `native_decide` | refused by the axioms |  
| a module that no kernel has checked | every declaration is checked here |  
| another definition below the same name, a weaker statement | the comparison names the constant that differs |  
| another `Nat.mul`, which the kernel computes by its name | compared with the reader's |  
| `Lean.reduceBool`: an answer by running a program | refused by name |  
| numbers stated twice, a file cut off, a theorem as its own proof | refused, with the line |  
| a proof that runs for ever, or fills the memory | stopped at the limits: undecided |  
| a name with a line break that says "proven" | names are shown on one line, with such characters as numbers |  
| another file for the second checker | all get one copy |  
| code that runs while the sender's source is compiled | the source is neither needed nor compiled |  
| two statements with the same hash | no hash is used |  
| a fault in one kernel | two are asked, and a third by `--also` |  

Each has a test in `probes/certificates/test/foolproof`, by `bash probes/certificates/test/run.sh`, but the first and the last four: the copy, the source, the hash, the fault.  

Beyond these, 156 forged files were tried on Linux, most of them both whole and with `--known Init`: no kernel took a false theorem as proven ([results](cloud/results/foolproof.md)).  

## What has to be trusted still  

- The reader's own machine, their copy of this program, their library and the module with the statement.  
- That at least one of the kernels asked is right about this proof.  
- **That the statement says what the reader means.** No program can check that. Whoever takes the statement from the sender has to read each definition in it.  

Foolproof in the strict sense is nothing. What is left is small, named, and in the reader's hands.  

## To do  

In this order:  

1. **A judge that counts**: limits that are the same on each machine, for readers who all have to come to the same answer. See below.  
2. **An independent third kernel** by name, where one is installed, with the settings that it needs.  
3. **The library by a hash**: a small file says of which library it was made, so that another version is told as such and not as a proof that fails.  
4. **The statement for people**: list each definition below the statement that is not of a library the reader names, as text to be read.  
5. **Large proofs**: Mathlib's may need more than the 4 GB of wean's memory.  

### The judge that counts  

It is not this program, which holds all of Lean, but wean's kernel alone, a small program without a library (`wean/Kernel/Main.lean`, `Statement.lean`). It compares two texts and shares neither the reading of the file nor the comparison with the first two judges.  

```bash
certificates state <file> --theorem <name> <module>              # the reader, once: the theorem without a proof, with all that it means
scripts/wasm.sh kernel --counted                                 # the small program
kernel-counted <steps> <pages> --proves <statement> <proof>      # 0 proven, 1 not proven, 2 no statement, 3 undecided, 124 stopped at a limit
```
`--proves` asks for the theorem that the statement ends with: what comes before it is what it means, and may hold theorems of the library that the proof does without. `--proves-all` asks for every theorem of the statement, for a file of several laws.  

What the kernel knows by its name (`Nat.add`, `Nat.div` and their like) it computes by itself and not by the definition beside it. A proof with another definition than the statement is refused. Whether the definition in the statement is the function that the kernel computes is not asked: who writes statements without Lean's library has to give the true ones, always the same.  

The statement is the reader's own and holds, besides the theorem, everything that the kernel knows by its name and the three axioms, so nothing in the proof can take their place unseen. It is only read, never declared. The proof is one of `seal`, whole: `--known` leaves out what this judge has nowhere to take from.  

- **Steps**: instructions of WebAssembly. `host run --steps <n>` ends the program after n of them, `host compile --counted` makes it count. Who does not ask for it pays nothing.  
  A proof of 17 MB takes 135339866765 of them on Linux with an Intel processor and on a Mac with an ARM one (notes/cloud/results/foolproof-small.md, "The honest proof").  
  The number is the same for the same program, the same two texts and the same names of the two files: a longer path is more to read. So both are given by a fixed short name from their own folder where numbers are compared. Under `--steps` a program has only the words of `COUNTED_WORDS` (`host/host.c`), which say the same on every system: it reads files and writes its answer, and has neither chance nor time, environment, other programs, network or code to load. What would write a file or asks for more is stopped (134).  
- **Memory**: `--pages <n>`, so that a program is told at the same place on each machine that there is no more.  
- **Depth**: Wasmtime's own limit is in bytes of machine code, which differ between processors. So the backend counts in a program made with `--counted` (`wean/Backend/Wasm.lean`, "A counted depth"): each function takes from a number what it keeps, by its parameters and locals, and the program ends where nothing is left. That is at half of the real stack, and a function keeps less in machine code than is counted for it, so this is never full first. If it is all the same, the machine says that it failed (134), and gives no verdict.  
- **The answer** belongs to the program's bytes and to the version of Wasmtime, whose hashes are named with it.  
- A copy or a fill of memory is one step, however long it is, so a limit in seconds stays around it as an outer guard. It never makes a no of a yes.  

### For those who cannot check again themselves  

Then someone has to be trusted, so this is never foolproof, only harder to cheat. It adds to the signed certificates and changes nothing in them:  

1. **The record names the proof** by the sha256 of its file and says where it lies, so that anyone can check any record at any time.  
2. **Several signers**: a record counts if, say, three of five who do not depend on one another have signed it, each after running the checkers. The benevolent key never counts among them.  
3. **A public log** in which nothing can be changed later. Who signs something false is seen, and nobody is shown another list than the rest.  
4. **Withdrawal and expiry**: a signed list of false records and faulty checkers which the reader's program looks at, and signatures that end after a time. The rules promise withdrawal; no program does it yet.  
5. **Keys in hardware**, and a way to replace one.  
6. **Samples**: machines that check records again at random, so that a lie is found soon.  
7. **An index is read as text or checked before it is mapped**: it is mapped as it is once its signature holds, and with `--benevolent` anyone can sign. It also has to be read only once, so that nobody can exchange it between the check and the use.  

### Later, as research  

A short proof that a kernel has run and said yes, checked in milliseconds without trust in anyone (a zero-knowledge virtual machine). wean's kernel is WebAssembly, for which such machines exist. The cost of making such a proof for a real theorem is not known and probably high.  

## Related work  

[comparator](https://github.com/leanprover/comparator), by Lean's own developers, answers the same question: a trusted statement against an untrusted solution, with allowed axioms and one or more kernels. It compiles the sender's source in a sandbox. Here the sender sends the finished proof as text, so nothing of theirs is run.  
