# Benevolent trust  

A certificate says: this statement was checked, it need not be proven again. Whoever reads it trusts someone. How much is said openly, in three steps, and the reader chooses.  

| step | who vouches | what it needs | what can go wrong |  
|---|---|---|---|  
| **Checked here** | nobody, the reader's own kernel | time | a fault of the kernel |  
| **Signed by wean** | the holder of a private key, who ran wean and the official Lean | trust in that one holder | the key is stolen, or the holder errs |  
| **Benevolent** | anyone who has the shared key and good will | trust in people | someone lies |  

## The benevolent key  

It is public on purpose: `probes/certificates/benevolent_key`, a private key that is no secret. Finding it in the repo is no leak, and it opens nothing else. So its signature does not say who signed, and it does not keep a liar out. It says:  

- **I ran the checkers**, and they accepted what stands here. Whoever signs without that breaks the one rule there is.  
- **The file is whole**: damage, a mix-up or a half-written file is found.  

That it can be trusted all the same does not come from the key. It comes from this: **every record can be checked again by anyone.** It names the statement by its fingerprint, the module, the axioms and the checkers with the sha256 of their files. A lie can be found by whoever looks, and one run is the proof of it.  

## Known by its hash  

A certificate does not write out what it proves. It holds no types, no definitions and no list of what the statement depends on, only one hash, the fingerprint:  

- Each constant in the statement stands there by its own hash. That one is taken of the constant's type, of its value where it can be unfolded, and of the hashes of all that these mention, down to the axioms and inductive types.  
- So one sha256 of 32 bytes stands for the statement with everything it means. If anything below it changes, the hash changes too.  
- The axioms and the certificates that a proof rests on are named by hashes as well. Names of theorems and modules are there for people; nothing rests on them.  

Whoever uses a certificate has the statement and its definitions at hand, computes the hash from them and looks it up. The certificate never says what the statement is.  

**Proving the wrong thing is very unlikely, not impossible.** If two different statements had the same hash, the certificate of one would be taken for the other, and no check of the reader's would notice.  

| how it could happen | how likely |  
|---|---|  
| by chance | among 10¹² different statements about 4 · 10⁻⁵⁴ |  
| on purpose: a true and a false statement made to share a hash | about 2¹²⁸ attempts, as long as nobody breaks sha256 |  
| by a fault in the program: two meanings written as the same bytes before they are hashed | no number can be given; this is the likeliest of the three. The rules and test vectors in [certificates.md](certificates.md) guard against it |  

Beside a lie, which the benevolent key does not prevent, chance and purpose hardly count. The hash says nothing about whether the checkers ran: that is what the signature is for.  

### Kinds of certificate  

- **By hash**: the kind described here. All certificates are of this kind, those signed with wean's private key too, so what is said above holds for both keys.  
- **Written out**: holds the statement with all its definitions and the proof too. The reader's kernel checks the proof, and the statement is compared part by part, so that neither a key nor a hash is trusted. It is meant for senders who may lie, stands beside the first kind and changes nothing in it: [foolproof-certificates.md](foolproof-certificates.md).  

## Rules  

- **Asked for, never assumed**: the private key is the default. Without `--benevolent` only wean's signature counts, and where a file has both, wean's is the one used and named.  
- **Never mistaken**: each key has its own name, namespace and file, `<file>.sig` and `<file>.benevolent.sig`. One does not pass for the other, and the answer says which one held.  
- **It does not climb by itself**: a record with wean's signature rests on no benevolent one. Benevolent records become wean's by being checked again here, by wean and by Lean, and signed as new ones; their old signature counts for nothing in that.  
- **Said in the report**: whatever used the benevolent key says so in plain words, in wean, in wap, and in Lean, where the name of the axiom in `#print axioms` holds it. So it also shows in what is built on it, by whoever reads it. It is never called proven outright, or checked by wean.  
- **Never for falsehood's sake**: the axioms that no certificate may rest on (certificates.md) are refused at every step.  
- **Withdrawn by content**: a record found false is withdrawn by its statement, a checker found wrong by the sha256 of its files, with all that was built on them. The shared key itself need not change: nothing rested on its secrecy.  

## Use  

```bash
scripts/certificates.sh sign <file>                  # wean's private key
scripts/certificates.sh sign --benevolent <file>     # the shared key
scripts/certificates.sh verify <file>                # only wean's counts
scripts/certificates.sh verify --benevolent <file>   # either counts; it says which
lean --certificates <file> <file.lean>               # proofs taken from what wean signed
lean --certificates <file> --benevolent <file.lean>  # and from what the benevolent key signed
lean --own-certificates <file> <file.lean>           # from what the reader wrote, unsigned
bash test/certificates/signature.sh
```

The public halves of both keys are in `probes/certificates/allowed_signers`. The format of the records is in [certificates.md](certificates.md), what `lean` takes in [certificates-in-lean.md](certificates-in-lean.md).  
