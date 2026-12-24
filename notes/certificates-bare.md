# A library without its proofs  

A proof is needed once, to be checked. Who imports a theorem uses its statement. `certificates bare` writes the module files of a library once more, with each proof that has a certificate replaced by the axiom that stands for the certificate. Everything else stays as it is, so Lean and wean import the copy like any library, only with less to hold in memory.  

```bash
certificates bare <new folder> --certificates <signed index> [--of <module>]… <module>…
LEAN_PATH=<new folder> lean <file>
```
`--certificates`, `--own-certificates` and `--benevolent` mean what they mean for `lean` (/Users/me/dev/angles/wean/notes/certificates-in-lean.md). `--of` writes only the modules whose names begin so. Lean looks for all modules of one root (`Init`, `Std`, …) in one folder, so whole roots are asked for.  

## What is replaced  
- The fingerprint of the statement is computed from the module itself and looked up in the index. A name proves nothing: another statement of the same name keeps its proof.  
- The certificate has to rest on Lean's three axioms alone. If there are several proofs of one statement, the one with the fewest axioms counts.  
- The axiom has the theorem's type and levels, and the name that `lean --certificates` would give it: `<theorem>._certificate.<module>.sha256_<fingerprint>.<whose word>`. The theorem stays a theorem, its value is this axiom.  

## What stays  
The kernel may look into a proof when it makes data from it. That can be only if the proposition has a recursor into every universe and a constructor with fields: `Acc`, `WellFounded`, `And`, `Iff` and their like, and definitions that unfold to them. Theorems that end in such a proposition keep their proofs. `Eq` does not belong to them: its recursor asks only whether both sides are the same.  

A theorem whose end is a variable can become a proof of such a proposition too. A term that would compute with it is refused, never taken.  

## Whose word it is  
The copy is trusted as every module file is: whoever imports it trusts whoever made it. `#print axioms` says that proofs are missing: `_certificate.wean`, `_certificate.unsigned` or `_certificate.benevolent` stands for all certificates of this voucher, beside the axioms that the certificates themselves rest on. A module of Lean's module system does not see the proofs of its imports, so the list that Lean keeps for it is corrected in the copy.  

## Sizes  
Module files in MB, with all proofs and without those that have a certificate.  

| Library | with proofs | without |  
|---|---|---|  
| `Init` | 371 | 218 |  
| `Std`, the part that Batteries imports | 91 | 60 |  
| Batteries | 99 | 74 |  

Lean's own modules hold programs and few proofs, so `import Lean` gains almost nothing. Mathematics gains most.  

## In wean  
`library.image` holds Lean's own library and is mapped as a whole, whatever is imported. A thinner copy of `Init` or `Std` is read into the heap beside it and costs memory instead of saving it. So for wean only what comes on top of Lean's library is written without proofs: `--of Mathlib`, not `--of Init`.  
