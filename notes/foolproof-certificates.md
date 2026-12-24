# Foolproof certificates  

The other certificates rest on trust in someone: the holder of a private key, or people of good will ([benevolent-trust.md](benevolent-trust.md)). This kind assumes that the sender lies, knows this program well and gains by a false proof.  

**A signature is no help against that**, not even one with a private key: it says who claims something, not that it is so. So this kind has no key, neither shared nor private. **The certificate carries the proof, and the reader's own kernel checks it.**  

```bash
certificates seal  <file> --theorem <name> <module>    # the sender: the theorem, its proof and all it rests on, as text
certificates prove <file> --theorem <name> <module>    # the reader: does it prove what my own module states?
```
The reader writes the statement into a module of their own, with `sorry` for the proof. `prove` ends with 0 only if the file proves it. No option makes it trust a signature.  

## What `prove` does  

1. It reads text, line by line, never a module file of the sender: a module file is mapped into memory as it is and may hold what no kernel has seen.  
2. It begins with an empty environment. Each declaration goes through the kernel, down to `Nat`. Numbers have to follow one another, so nothing is stated a second time with another meaning. What the file says about recursors is not read: the kernel makes them.  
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
| code that runs while the sender's source is compiled | the source is neither needed nor compiled |  
| two statements with the same hash | no hash is used |  
| a fault in the kernel | two kernels: the same program built by Lean runs Lean's, built by wean it runs wean's. Any other checker of the lean4export format can read the file too |  

Each has a test in `probes/certificates/test/foolproof`, by `bash probes/certificates/test/run.sh`, but the first, the eighth, the ninth and the last.  

## What has to be trusted still  

- The reader's own machine, their copy of this program, their library and the module with the statement.  
- That at least one of the kernels asked is right about this proof.  
- **That the statement says what the reader means.** No program can check that. Whoever takes the statement from the sender has to read each definition in it.  

Foolproof in the strict sense is nothing. What is left is small, named, and in the reader's hands.  

## To do  

In this order:  

1. **Limits**: a file can be made to run for ever or to fill the memory. That proves nothing false, but it stops the reader. `prove` needs limits of time and memory, with an answer of its own.  
2. **Both kernels by one command**, and an independent third one where it is installed. All have to agree.  
3. **Small files**: a proof brings all of its library with it; a statement of one line takes 17 MB with `omega`. What the reader's library has already need only be named and compared, not proven again.  
4. **The statement for people**: list each definition below the statement that is not of a library the reader names, as text to be read.  
5. **Large proofs**: Mathlib's may need more than the 4 GB of wean's memory.  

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
