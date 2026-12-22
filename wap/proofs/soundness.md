# What we trust about soundness  

Wap can develop useful checked proofs without first formalizing its entire metatheory. The discipline is to say  
exactly what a result assumes, keep those assumptions small enough to discuss, and leave an independent checker a  
precise claim to establish. A reasonable belief is support for development, not a completed proof.  

## The claim  

Logical soundness means that a derivation accepted by the checker has the meaning its conclusion claims, under an  
interpretation in which its hypotheses and declared axioms hold. It does not mean that every axiom somebody writes  
is true. Consistency is the narrower consequence that an environment satisfying those assumptions cannot derive  
`False`.  

Executable correctness is another claim: the compiled program behaves according to the meaning used by its proofs.  
A correct proof of an equation about mathematical integers does not by itself establish that a wrapping machine  
operation obeys that equation. Runtime effects, foreign calls and the compiler's translations have their own  
contracts.  

The statements below are obligations about the system. They do not enter ordinary programs as axioms and give the  
prover no additional powers. A theorem about an abstract checker is conditional on the supplied checker's contract;  
calling a parameter `sound` does not prove that the implemented checker satisfies it.  

## What different kinds of evidence establish  

| Evidence | What it establishes | What remains trusted |  
|---|---|---|  
| A fresh source proof accepted by wap | The running checker accepts this proof of this statement. | The rules, checker implementation, its build and execution. |  
| A reported empty `axioms of` list | The checker reports no object-language axiom dependencies for that declaration. | Dependency accounting and the implementation trust base. |  
| A reused certificate or compiled theorem | A result from a trusted producer is available under the reuse contract. | The producer's check, provenance, applicable statement and dependencies, and dependency disclosure. |  
| An independently checked Lean proof | Lean accepts the exact statement and proof it receives, relative to their axioms. | Lean's trust base and correspondence with the intended wap statement. |  
| Tests, examples and self-hosting | Particular executions satisfy their checks; some regressions and counterexamples are excluded. | The universal claims that these executions do not cover. |  

Wap uses a benevolent trust policy for certificate and compiled-theorem producers. Reuse does not require the proof  
body to travel with the result or to be checked again on every import. This is a deliberate trust boundary, not a  
fresh local proof check. A signature can establish who supplied an artifact; it does not establish that its theorem  
is true or that it applies to the present definitions. Producer trust, applicability and axiom disclosure are three  
separate requirements. The policy does not turn an unidentified arbitrary artifact into a mathematical proof.  

The corresponding language contract is [trusted certificates and compiled theorems](https://github.com/pannous/wap/wiki/proof#trusted-certificates-and-compiled-theorems).  
The implementation boundaries are described in [the theory notes](../../notes/theory.md) and  
[the consistency plan](../../notes/coc-plan.md).  

## The belief ledger  

Each row names a claim that can be reviewed or replaced by a proof independently. Believing every row is not a  
machine-checked proof of their composition: the connections between their exact statements also need checking.  

| Assumption | Precise obligation and boundary | Why it is a reasonable working belief | What would discharge it |  
|---|---|---|---|  
| The logical rules have a compatible interpretation | The chosen universes, dependent functions, propositions, equality, inductives and quotients admit an interpretation validating the declared rules and chosen logical axioms. | These mechanisms follow an established family of dependent type theories; the plan spells out the intended interpretation. Similarity alone is not a proof for wap's exact combination. | A model or soundness theorem for the exact rules, with its own mathematical assumptions listed. |  
| Specialized rules preserve that interpretation | Structure equality, mutual/nested inductive translations and numeric shortcuts preserve the relevant judgments and meanings, subject to their stated side conditions. | Their intent can be compared with the general constructions they replace. Each shortcut has a smaller local obligation than a theorem about the entire language. | Separate proofs of the transformations and shortcuts, including positivity, universe and arithmetic conditions. |  
| The checker implements its rules | Every successful checker judgment is licensed by the declared rules in its actual environment. Failure or exhaustion grants no judgment. | A small rule implementation, review and outcome tests make discrepancies easier to find. They do not prove this universal implication. | A refinement proof between the executable checker and a precise rule relation, covering every accepting path. |  
| Dependency reports are faithful | A theorem's reported assumptions include the axioms its derivation depends on, including through imported declarations and reused results. | Explicit dependency accounting makes the claim inspectable and testable. | A dependency-preservation invariant for declaration creation, serialization, import and reuse, plus their composition. |  
| Reused results come from trusted checks and still apply | The trusted producer accepted the stated result under the recorded definitions and assumptions; reuse refers to the same statement and the dependencies relevant to that proof. | Trusted producers and explicit applicability records allow useful reuse without repeated proof checking. | Producer validation and applicability invariants; independent proof checking can discharge particular results. A signature alone cannot discharge this row. |  
| Execution implements the proved meaning | Compilation, erasure, recursion translation and host primitives implement their specified meaning within explicit arithmetic and effect conditions. The checker itself also runs as built. | Source review, boundary contracts and executions compare implementation behavior with that meaning. | Refinement or simulation proofs for the translations and primitives, with explicit runtime, toolchain and hardware assumptions. |  
| External checking preserves the claim | Exported definitions, hypotheses, conclusion and proof correspond to the wap judgment being reported; unsupported constructs are not silently replaced by stronger assumptions. | Explicit export and independent checking expose disagreements between implementations. | A faithful-translation theorem, or independently justified correspondence for the checked fragment, together with the external checker's accepted proof and axiom report. |  

If the first three assumptions fail, an accepted derivation can lack its intended meaning. If dependency reporting  
fails, a true conditional result can be presented with conditions missing. If reuse fails, a valid producer result  
can be applied to the wrong statement or definitions. If execution fails, a logical theorem can remain valid while  
the running program violates it. If export correspondence fails, the external checker can correctly prove the wrong  
claim. These are different failures and require different evidence.  

## How to use conditional proofs  

An acceptance argument can be split into two contracts: accepted input supplies a checked judgment, and a checked  
judgment supplies the intended conclusion. Composing those contracts is a small logical derivation. Establishing  
either contract for the actual parser, checker or import path is a separate implementation obligation.  

Likewise, two transformations preserving a stated invariant preserve it when composed. This gives a useful shape  
for a compiler argument without assuming that any particular pass already has a preservation proof. Stronger  
assumptions can replace weaker ones when an explicit implication connects them.  

Certificate reuse has the same structure. A trusted-origin claim and a current-applicability claim are inputs to  
the reuse argument; neither is manufactured by calling the result a certificate. An accepted conclusion remains  
conditional on both claims and on the producer's logical assumptions.  

## The checked supplement  

[soundness.lean](soundness.lean) is a small, independently checked library in namespace `Wap.Soundness`.  
It uses Lean's core logic, without additional packages, new axioms or unfinished proofs.  

| Theorem | What follows from its explicit premises |  
|---|---|  
| `implication_chain` | Two implications compose. This also lets a stronger hypothesis replace a weaker one. |  
| `acceptance_sound` | If acceptance supplies a checked proposition, and every checked proposition holds, every accepted proposition holds. |  
| `soundness_excludes_false` | A predicate satisfying that reflection contract cannot accept `False`. |  
| `stage_preservation` | Two transformations preserving their respective predicates preserve the composed predicate across the composed transformation. |  
| `certificate_reuse` | Trusted origin and applicability supply a checked statement under the producer contract; the checker's contract then supplies its meaning. |  

These are conditional proof schemas. Their premises are universally quantified arguments, not global axioms. An  
empty logical-axiom report therefore does not remove their premises. In particular, `accepts` is an abstract  
predicate over Lean propositions, not the implementation of wap's checker. `stage_preservation` does not identify  
any actual compiler pass, and `certificate_reuse` does not implement signature or dependency checking. Connecting  
those parameters to wap is exactly the work named in the ledger.  

[The outcome test](../../test/wap/test_soundness.sh) checks the source with Lean and requires an empty `#print axioms`  
report for each of the five theorems. This is evidence for the schemas, not for the ledger's implementation claims.  

### The Wap proof boundary  

The existing Wap example below is a recorded failing outcome in `test/wap/test_theory_verify.wap`:  

```wap
law self_implies(p: Prop): p implies p := h => h
```

The current verifier refuses its lambda proof, reporting that a law's proof is `refl`, its statement computed, or  
`by` the laws it follows from. The companion verifier with the current tree reproduces the refusal; using the  
installed seed is not the sole cause. Generic Wap versions of these schemas are therefore blocked. The Lean file  
is an explicitly separate supplement, not evidence that wap accepts these proofs. The reproduction and checker  
artifact are recorded on the `soundness-dossier` task; the existing test retains the desired Wap behavior.  

## Independent checking, without a proof project on the critical path  

For each ledger row, keep the exact statement, its definitions, its dependencies and the relevant implementation  
boundary together. A future Lean development can discharge one row at a time. The theorem it proves should match  
that statement, rather than a convenient model with the difficult side conditions omitted.  

Declaring the same belief as a Lean `axiom` only transfers the assumption. Replacing it with a proof establishes it  
relative to the assumptions of that proof. A successful export check similarly establishes one exported result; it  
does not prove the soundness of every wap rule or the fidelity of every future export. Lean's `#print axioms` makes  
the remaining logical dependencies visible; it is not an audit of the compiler, operating system or hardware.  

The immediate work is to keep the interfaces precise, check useful local derivations, preserve axiom provenance,  
and test the implementation at those boundaries. A complete formal metatheory is an independent body of work, not  
a prerequisite for each language or library improvement.  
