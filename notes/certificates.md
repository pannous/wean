# Certificates: a statement proved once is never proved again  

A certificate says: this statement follows from these axioms, and these checkers accepted a proof of it. It holds no proof. Three sides use one format: wap (its open laws, answered by Lean's tactics), Lean's own frontend (a proof with a certificate is not run again), and the library (one certificate for each theorem that is checked already).  

## What names a statement  

The **fingerprint** of a closed statement is a sha256 over the statement and, through its constants, over everything it means. Each constant stands there by its own fingerprint, never by its name alone:  

| constant | its fingerprint is taken of |  
|---|---|  
| definition | type and value; not its name, for it can be unfolded |  
| theorem | its type; the proof does not matter |  
| axiom, opaque constant | **its name** and type, an opaque one's value too |  
| inductive type, constructor, recursor | **the names** in its block, parameters, the types of all, and the place in the block |  
| quotient | the name |  

- Names of axioms, opaque constants and inductive types have to be in it: with `axiom a : Nat` and `axiom b : Nat`, `a = a` is proven and `a = b` is not, and without the names both would be the same statement.  
- Left out is what the kernel does not read: names of binders, how arguments are given, hints for unfolding, metadata, positions. Universe parameters stand by their place.  
- Each form of term and of constant begins with a tag of its own, and every text and list with its length, so that no two different statements are written as the same bytes. The format's version is the first thing in it.  
- A name is written part by part, each with its length and whether it is a text or a number: `«a.b»` and `a.b` are two names. A constant stands with the count of its universe parameters, a use of it with its levels.  
- Inside an inductive block its own types and constructors stand by their place in it, the constructors in their order.  
- What the kernel reads into a term without a name there is written too: a text literal brings the fingerprints of `String`, `String.ofList`, `List`, `List.nil`, `List.cons`, `Char`, `Char.ofNat` and `Nat`, a number literal that of `Nat`, a projection that of its structure, with the place of the field.  
- A constant that is `unsafe` or `partial`, a free variable, a hole: no fingerprint, refused aloud.  

So a certificate does not grow old. Where a definition below the statement changes, the fingerprint is another one, and the old certificate stays true of the old statement. The proof's own lemmas are not in it: a statement stays proven whatever becomes of the lemma it was proven with.  

## What must be Lean's own  

The kernel computes some constants by their names: `Nat` and its operations, `Bool`, `String`, `Char`, `Eq`, `Quot`. In an environment with another `Nat` or `Nat.add` it proves `False` from no axiom, and `False` has its usual fingerprint. So before anything is certified, each constant that the kernel knows by name is compared with a fixed table of fingerprints, made from Lean's own library; one that differs or is missing though used: nothing of that environment is certified.  

The fingerprint's encoding is fixed byte by byte by test vectors: small statements with their bytes and their sha256, among them every pair above that must not be the same.  

## The record  

`{"format": 1, "statement": <fingerprint>, "axioms": [{"name", "fingerprint"}…], "checkers": [{"name": "wean <commit>", "lean": "4.34.1", "files": [{"name": "wean.cwasm", "sha256"}, {"name": "certificates", "sha256"}]}…]}`, one line each; the axioms are all that the proof rests on, directly or not. For wap also `question`, the digest wap itself gave the statement, `export`, the sha256 of its file, and `constants`, the names it reaches; such a record has `"format": 2`: the digest covers all that the question reaches, by content.  

- A proof may rest on `propext`, `Quot.sound` and `Classical.choice`, known by their fingerprints. Any other axiom is named in the record, and the certificate serves only where that axiom, by its fingerprint, stands already and the reader allows it. Never allowed: `sorryAx`, `Lean.ofReduceBool`, `Lean.ofReduceNat`, `Lean.trustCompiler` and the axioms that `native_decide` and `bv_decide` make for themselves.  
- The axioms are those reached from the proof and from the statement, through types, values, proofs and constructors.  
- `uses` names the fingerprints of the certificates a proof itself was built on; their axioms are taken over.  
- Of two records for one statement each stands for itself: either may be used, their axioms are never mixed. A format that is not known is refused aloud.  
- A signature covers every byte of a record, `axioms`, `uses` and `checkers` included: nothing in it can be changed alone.  
- **A checker is what its `files` say**: the sha256 of the file with the kernel and of the program that called it. For wean the kernel is in `wean.cwasm`, for Lean in the toolchain's `libleancpp.a`, from which it is linked into the program, or in `libleanshared` where `lean --run` runs it; a program run from source is its file and its compiled modules. The files are read when the checker starts and again at its end: if one is another by then, there are no records, and it says why. `name`, with a commit, is for people alone. The host that runs the WebAssembly, the system and the processor are not named.  
- Two checkers with other files are two checkers, whatever their names: a library is indexed only if each module and its imports were checked by the same files.  
- Once a signed record exists, any change of the fields raises `format`, and who reads a number it does not know refuses the record.  
- A record is believed only from a place the reader chose: the folder given on the command line, or a file with a signature of a key the reader trusts. Never from the source that is being checked.  
- **All checking is done when the record is made.** wean checks, the official Lean checks after it, each is entered under `checkers`. Who reads a record proves nothing and runs no checker: it looks up the fingerprint and compares the signature.  
- Each checker writes only its own entry, after it has checked the proof in an environment that holds nothing but what it checked.  
- A checker found wrong is withdrawn by the sha256 of its files, with all it alone vouched for and all that was built on that by `uses`.  

## The signature  

One for a whole file of records or an index, beside it as `<file>.sig`: `scripts/certificates.sh sign <file>` and `verify <file>`, by `ssh-keygen -Y` with an ed25519 key, the name `wean` and the namespace `wean-certificate`. The private key is `~/.ssh/wean_certificates` on one Mac, never in git; the public one is `probes/certificates/allowed_signers`. Beside it there is a shared key for [benevolent trust](benevolent-trust.md), which counts only where the reader asks for it. Only what wean's own scripts made here is signed. `probes/certificates/records.jsonl` is a signed sample, whose `question` digests are not wap's own; `bash test/certificates/signature.sh` checks them.  

## What a certificate does in Lean  

The kernel is not changed and is told no lie. A theorem taken from a certificate enters as an axiom of a reserved name that holds the fingerprint, and the theorem is defined as that axiom. The kernel checks that its type is the statement.  

- The axiom's name holds the fingerprint, the module and the theorem, for two modules may name the definitions of one statement differently, and Lean joins only equal axioms. The prefix is refused in source text; on import the fingerprint is computed again from the type and the record looked up.  
- A proof that is an axiom does not compute: where a later declaration fails since the kernel has to look into the proof (`Acc.rec`, `And.rec`), the theorem is proven after all, with a line that says so.  
- What the skipped proof would have added besides, helper declarations and messages, is missing; a theorem whose helpers are used later is proven.  
- `#print axioms` names each certificate used, with the axioms below it. Nothing taken from a certificate looks like a proof that was checked here.  
- It is an option of the command line, off unless given: without it wean answers as Lean does, certificates or none.  
- Only what is a proposition can come from a certificate; a definition is computed with and has to be there.  

## Answers for a Wax program  

```bash
scripts/certificates.sh answer program.wax program.jsonl proof.lean   # Wax asks, wean and Lean check, wean signs
wax verify --answers program.jsonl program.wax
```

- The questions come from Wax itself, run anew here (`--again`, so that no lemma stands in the export as an axiom because Wax has a certificate of it). A question file made elsewhere could put one law's digest over another theorem.  
- The digest is the one of the Wax that writes it: `--wax <program>` names the Wax that is to read the answers.  
- A proof file imports `Exported`, and `Bridge` for wap's integers as Lean's; a theorem that states the question exactly answers it, whatever its name. What no file proves is tried with Lean's tactics.  
- The proof is checked again by each kernel in an environment that holds the export alone; nothing of the proof file runs there. Compiling the file does run its code, so one from elsewhere is read first.  
- What a program does not define is an axiom in its export, among them `Fail : α` for every `α`, from which anything follows, and a question may name it. So each use of such an axiom has to be of a type for which a value can be built there; else the proof is refused with the place. The record names only Lean's own axioms.  

## What it does not do  

A certificate answers its own statement, up to the names of variables and of definitions, not a similar one. An imported theorem is never proven again by Lean as it is. What is saved is a proof run again after a change elsewhere, the kernel's second check of a library, and the search for a statement someone has already proven under another name.  

## Checked by  

`bash test/certificates/questions.sh`: a program of wap, its laws exported as open questions, answered by wean and by Lean, one of them by a proof written by hand; the true ones get a record with both checkers, the false one none, though a file proves it from `Fail`.  
