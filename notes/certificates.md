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
- A constant that is `unsafe` or `partial`, a free variable, a hole: no fingerprint, refused aloud.  

So a certificate does not grow old. Where a definition below the statement changes, the fingerprint is another one, and the old certificate stays true of the old statement. The proof's own lemmas are not in it: a statement stays proven whatever becomes of the lemma it was proven with.  

## The record  

`{"format": 1, "statement": <fingerprint>, "axioms": [{"name", "fingerprint"}…], "checkers": [{"name": "wean <commit>", "lean": "4.34.1"}…]}`, one line each; the axioms are all that the proof rests on, directly or not. For wap also `question`, the digest wap itself gave the statement, `export`, the sha256 of its file, and `constants`, the names it reaches.  

- Never certified: a proof that rests on `sorryAx`, `Lean.ofReduceBool`, `Lean.ofReduceNat` or `Lean.trustCompiler`, and a proof that was itself taken from a certificate, unless that certificate's axioms and checkers are taken over.  
- Each checker writes only its own entry, after it has checked the proof in an environment that holds nothing but what it checked.  
- A checker found wrong is withdrawn by its name, with all it alone vouched for.  

## What a certificate does in Lean  

The kernel is not changed and is told no lie. A theorem taken from a certificate enters as an axiom of a reserved name that holds the fingerprint, and the theorem is defined as that axiom. The kernel checks that its type is the statement.  

- `#print axioms` names each certificate used, with the axioms below it. Nothing taken from a certificate looks like a proof that was checked here.  
- It is an option of the command line, off unless given: without it wean answers as Lean does, certificates or none.  
- Only what is a proposition can come from a certificate; a definition is computed with and has to be there.  

## What it does not do  

A certificate answers its own statement, up to the names of variables and of definitions, not a similar one. An imported theorem is never proven again by Lean as it is. What is saved is a proof run again after a change elsewhere, the kernel's second check of a library, and the search for a statement someone has already proven under another name.  
