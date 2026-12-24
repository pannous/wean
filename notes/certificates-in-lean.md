# Certificates in Lean's frontend  

How wean's Lean takes proofs from certificates and writes them. What a certificate is and when it holds stands in notes/certificates.md.  

## Use  

| switch | |  
|---|---|  
| `--certificates <file or folder>` | theorems and examples with a certificate there are not proven. A file ends with `.certificates`, a record a line, or with `.index`, an index over many (`wean/Certificates/Record.lean`), which is mapped as it is. Of a folder all such files count, in the folders below it too. Each file needs wean's signature beside it, `<file>.sig`. |  
| `--benevolent` | a file with only the benevolent signature, `<file>.benevolent.sig`, is taken as well ([benevolent-trust.md](benevolent-trust.md)). |  
| `--own-certificates <file or folder>` | as `--certificates`, for what the reader has written: a file without a signature is taken. |  
| `--allow-axiom <name>` | certificates may rest on this axiom besides `propext`, `Quot.sound` and `Classical.choice`; it has to stand in the environment as the record means it. |  
| `--write-certificates <file>` | adds a record for each theorem and example of the file that the kernel checked in this run and that has none there. The file ends with `.certificates` and has no signature. |  

They are for one file that is read, not for `--run`, `--stdin` or `--server`. A record of another format or a line that is none is an error before the file is read. Without the switches wean answers as Lean does; only `#print axioms` says more, where a certificate was used.  

## Whose word it is  

| the file has | `--certificates` | `--own-certificates` |  
|---|---|---|  
| wean's signature, with the benevolent one or without | wean's word | wean's word |  
| only the benevolent signature | refused; with `--benevolent` taken as that | the same |  
| no signature | refused | the reader's own word |  
| a signature that does not hold, of either kind | refused | refused |  

Refused means an error that names the file and the way out, before anything is read; the exit code is 1. So nothing unsigned passes silently for the reader's own: they say that it is.  

Where several vouch for a statement, wean's word counts before the reader's own, and that before the benevolent one. It is said in three places:  

- wean's line: `wean: 937 proofs taken from certificates, 925 of them signed by wean with its private key, 12 of them signed with the benevolent key, which is public`. The line for a file with errors has the same words, and lake shows both.  
- the name of the axiom, whose last part is `wean`, `unsigned` or `benevolent`. So every reader of a module made with certificates sees it by `#print axioms`, in Lean too, and in all that is built on it. The name is a claim, as all in a module file is.  
- wean's own line below `#print axioms`: by the record, if it is given, else by the name.  

What rests on a benevolent certificate gets no record by `--write-certificates`: a record has no place to say so.  

`ssh-keygen` checks the signatures, as a process of its own; without it nothing signed is taken. The public keys are those of `probes/certificates/allowed_signers`, compiled into wean, so no file beside the program can replace them; other keys need another build of `wean/Certificates/Given.lean`. The file is read after its signature was checked, so who can change it in between can deceive the reader.  

## Where a proof is skipped  

No module of Lean is changed. Lean finds its elaborators in tables by the kind of syntax, and `wean/Certificates/Elaborate.lean` puts its own before three of them when wean starts:  

- **declaration**: wraps the body of a `theorem` or `example` in a node of its own kind and hands all to Lean's `elabDeclaration` (`Lean/Elab/Declaration.lean`, `Lean/Elab/MutualDef.lean`).  
- **that node**: a term elaborator. Lean calls it where it would elaborate the body (`elabFunValues`). By then the statement is final: for a theorem its section variables are chosen from the header alone (`withHeaderSecVars`), its universes are those of the header, and in an async run its signature is committed. The elaborator closes the expected type over the local variables and looks for a certificate. With one, the proof is the certificate's axiom applied to the variables; without, the body is elaborated as ever.  
- **`#print axioms`**: Lean's answer, then a line for each certificate.  

So the certificate cannot change a statement: at most it does not fit. Two closed statements are tried: over all variables that are there, as a theorem has it, and over those that the statement needs, as an example has it.  

The kernel's check runs as for every theorem, async or not (`Lean/AddDecl.lean`). The axiom's name begins with the theorem's, `<theorem>._certificate.<module>.sha256_<fingerprint>.<whose word>`, for a theorem elaborated async may only add names below its own. The part `_certificate` is refused in the names that a source declares.  

## What is always proven  

- a statement with a hole or with `sorry`, and what is no proposition;  
- a body with `where` or `let rec`, for later text can name what these declare;  
- a body with `termination_by` or `decreasing_by`;  
- `:= rfl`, for Lean marks such a theorem as an equation that holds by computing, and `dsimp` uses it so;  
- a theorem with an attribute that is not Lean's own, for it may read the proof;  
- theorems in a `mutual` block, propositions declared by `def` or `instance`, fields by `where`, and each `by` inside a definition, whose statement is often still open.  

## What is lost with a skipped proof  

Its messages: errors of its tactics, warnings of linters, output of `trace` and `#guard_msgs`. Its helper lemmas `foo._proof_1`, `foo.match_1`. What `#print` shows of its proof: the axiom. A theorem with a certificate whose written proof is broken passes: the statement is proven, the text is not looked at beyond its syntax.  

A proof that is an axiom does not compute. Where the kernel has to look into a proof (`Acc.rec`, `And.rec`), or where a later text names a lost helper, an error comes that Lean has not. So with certificates wean keeps what it says until the end. If there is an error and a certificate was used, it says so in a line on stderr and reads the file again without certificates; the answer is then Lean's own. A tactic that fails without an error, as in `first | decide | simp`, may choose another way.  

A module compiled with certificates holds the axioms. An importing file that needs such a proof to compute fails, and a line names the modules.  

## Modules  

A file with the `module` header sees other modules without their hidden bodies. A statement means these bodies all the same, so its fingerprint is taken from the same imports loaded with their private parts. The library's certificates, made from whole environments, so serve there too. A name that the file gives to a constant of its own while an import hides another below it gets no fingerprint, and no statement that means it.  

## Writing  

A file's own elaborators can put a constant into its environment that no kernel has seen (`addDeclCore` with `doCheck := false`, `debug.skipKernelTC` for a moment). So the environment proves nothing. When the file is read, its imports, as its header names them, are loaded once more, apart from it, and the kernel checks all of the file's own constants on them (`Kernel.Environment.replay` in `Lean/Replay.lean`). What it then has as a theorem, but Lean's internal ones, gets a record, with the statement that it accepted and the axioms reached from there (`Library.certify`). If it refuses one constant, there are no records of the file, and it says which. Examples are kept when their command ends, for they are then forgotten; each is checked on the file's constants, as a theorem, and one that is refused has no record alone.  

Nothing is written either if the file has an error, or if a constant that the kernel knows by name is not Lean's. A proof built on certificates takes over their axioms and names them in `uses`; one that itself came from a certificate gets no second record.  

**The imports are taken as they are**: a module file with an unchecked theorem makes false records of the files that import it. So the records of a run are the reader's own, for the next run on the same machine. They are never signed and never passed on. Records for others come from the program `certificates` (`probes/certificates/Main.lean`), which replays every module down to the first.  

The checker is `wean <stamp>`, the stamp of the library that this wean was built with, by which `lake` knows it too. Its file is `wean.cwasm`, which holds the kernel and all else that the command runs. Its sha256 is taken before the file is read. Before the records are written its size, date and inode are compared, and only if one differs the sha256 is taken again; if that differs too there are no records. The record names the theorem and its module as its place.  

## What it saves  

CPU seconds:  

| file | without | writing | reading |  
|---|---|---|---|  
| `tests/elab/grind_omega_tests` | 7.5 | 16.6 | 0.4 |  
| `tests/elab_bench/cbv_aes` | 6.3 | 13.5 | 1.9 |  
| `src/Init/Data/List/Lemmas` | 8.7 | 13.9 | 3.2 |  
| `src/Init/Data/BitVec/Lemmas` | 24.3 | 45.9 | 5.6 |  
| `src/Std/Data/DHashMap/Internal/WF` | 3.6 | 8.1 | 1.5 |  

Much where proofs are heavy: a file is read in two fifths to a twentieth of the time, whether it is the file that was certified or one whose imports have changed. Little for a whole package: the 192 modules of Batteries take 134 s in place of 152 s, for most of that time goes into starting, imports and definitions. Writing costs the kernel's second check of the file and the sha256 of `wean.cwasm`, 2 s. An error after a proof was taken costs the reading with certificates on top of the reading without: 12 to 13 s in place of 10.5 to 11.5 s for a file with 271 taken proofs.  

A library whose proofs are left out altogether: /Users/me/dev/angles/wean/notes/certificates-bare.md  
