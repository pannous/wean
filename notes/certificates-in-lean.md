# Certificates in Lean's frontend  

How wean's Lean takes proofs from certificates and writes them. What a certificate is and when it holds stands in notes/certificates.md.  

## Use  

| switch | |  
|---|---|  
| `--certificates <file or folder>` | theorems and examples with a certificate there are not proven. A file ends with `.certificates`, a record a line, or with `.index`, an index over many (`wean/Certificates/Record.lean`), which is mapped as it is. Of a folder all such files count, in the folders below it too. |  
| `--allow-axiom <name>` | certificates may rest on this axiom besides `propext`, `Quot.sound` and `Classical.choice`; it has to stand in the environment as the record means it. |  
| `--write-certificates <file>` | adds a record for each theorem and example of the file that the kernel checked in this run and that has none there. |  

They are for one file that is read, not for `--run`, `--stdin` or `--server`. A record of another format or a line that is none is an error before the file is read. Without the switches wean answers as Lean does; only `#print axioms` says more, where a certificate was used.  

## Where a proof is skipped  

No module of Lean is changed. Lean finds its elaborators in tables by the kind of syntax, and `wean/Certificates/Elaborate.lean` puts its own before three of them when wean starts:  

- **declaration**: wraps the body of a `theorem` or `example` in a node of its own kind and hands all to Lean's `elabDeclaration` (`Lean/Elab/Declaration.lean`, `Lean/Elab/MutualDef.lean`).  
- **that node**: a term elaborator. Lean calls it where it would elaborate the body (`elabFunValues`). By then the statement is final: for a theorem its section variables are chosen from the header alone (`withHeaderSecVars`), its universes are those of the header, and in an async run its signature is committed. The elaborator closes the expected type over the local variables and looks for a certificate. With one, the proof is the certificate's axiom applied to the variables; without, the body is elaborated as ever.  
- **`#print axioms`**: Lean's answer, then a line for each certificate.  

So the certificate cannot change a statement: at most it does not fit. Two closed statements are tried: over all variables that are there, as a theorem has it, and over those that the statement needs, as an example has it.  

The kernel's check runs as for every theorem, async or not (`Lean/AddDecl.lean`). The axiom's name begins with the theorem's, `<theorem>._certificate.<module>.sha256_<fingerprint>`, for a theorem elaborated async may only add names below its own. The part `_certificate` is refused in the names that a source declares.  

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

After the last declaration each theorem in the environment that the kernel checked, but Lean's internal ones, gets a record with the axioms that `#print axioms` finds. Examples are recorded when their command ends, for they are then forgotten. Nothing is written if the file has an error, if `debug.skipKernelTC` was set, or if a constant that the kernel knows by name is not Lean's. A proof built on certificates takes over their axioms and names them in `uses`; one that itself came from a certificate gets no second record.  

The checker is `wean <stamp>`, the stamp of the library that this wean was built with, by which `lake` knows it too. Its file is `wean.cwasm`, which holds the kernel and all else that the command runs; its sha256 is taken before the file is read and again before the records are written, and if it differs there are none. The record names the theorem and its module as its place. What the file imports was checked by whoever made these modules; the record vouches for the file's own proofs.  
