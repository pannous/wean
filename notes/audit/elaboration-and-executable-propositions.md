# Unified elaboration and executable propositions

Wap gives a predicate one definition. A program can branch on it, a subtype can require it, and a law can prove it. The compiler should resolve the same names, overloads, conversions and binders in all three uses. The kernel checks the resulting mathematical term independently.

This is a companion to [One elaborator](one-elaborator.md). The language rules come from [proposition](https://github.com/pannous/wap/wiki/proposition), [decidability](https://github.com/pannous/wap/wiki/decidability), [effect](https://github.com/pannous/wap/wiki/effect) and [proof](https://github.com/pannous/wap/wiki/proof).

## One bool, three questions

```wap
positive(n: int): bool := n > 0
law five: positive(5) := refl
```

| Question | Answer |
| --- | --- |
| What does `positive(x)` denote? | A proposition of type `bool`, even when false. |
| What does `h: positive(x)` provide? | Evidence that the answer is yes. A proof can use it and erasure can discard it. |
| Can code branch on it? | Yes when the compiler has executable code for the decision and the context permits its effects. |

Keep one source-level `bool`. Preserve the kernel's proof structure for implications, quantifiers and inductive families. Reflection lets a computation returning yes discharge a goal. A false expression still typechecks as a bool. No program can distinguish two proofs of the same proposition.

Classical reasoning and runtime decisions have different requirements. Track classical dependencies in proof reports and enforce `use constructive`. A proof of excluded middle supplies no executable branch selector. A separately implemented decision procedure can supply one.

## P0. Finish S7 and measure the right work

1. Give each function instance a stable key. Extend one context as parameters, lets, patterns, lambda binders and branch premises enter scope. Reuse those locals in the term. Separate instances of a generic function must never share instance-specific facts.
2. Build each node's meaning from its form, the context and its children's meanings. Use the same writer for inserted conversions and rewritten nodes. Close the function over its parameters once. Compile recursion on terms. Resolve promised dependencies and purity on demand.
3. Distinguish a known term, a pending dependency, a runtime-only form and a refusal. Record the reason at its origin. Reuse existing facts where possible. A caught elaboration error must remain diagnosable.
4. Remove the per-form writers and recursive reconstruction once the measurement below reaches zero. Keep independent kernel checking and the runtime lowering pass.

**Measurement.** [The probe](../../scripts/typed-once.sh) counts missing TERM facts. [The reader](../../wap/core/analyze/terms.wap) can also reject a present fact because its locals or callees are unavailable. Count actual fallback calls from `term_of` into `form_term`, split by reason. Exclude initial term construction. Key the count by instance and node, retaining source coordinates for display. A failed verification run cannot count as zero work.

**Exit criteria.** Zero reconstruction on the laws, loops, subtype, lambda and generic probes. Include shadowing, two instantiations at one source site and a rewritten branch. Compare proof verdicts, dependencies and runtime outputs against the same baseline. Record self-compile stage costs and peak memory.

## P0. Make kernel coverage interpretable

Report two independent dimensions per instance.

- **Computational content** — checked definition, opaque signature, runtime-only form, pending dependency or refusal.
- **Logical dependencies** — explicit axioms, classical principles, open proofs and claims introduced by assumed results, including subtype conditions.

Report checked definitions divided by eligible pure instances, with exclusion counts by reason. Determine eligibility independently of whether translation succeeded. This prevents a failed translation from improving coverage. Compare direct compilation with importing a compiled module. A refused proof must remain refused transitively in both paths.

## P0. Check erasure against observable behavior

[Call erasure](../../wap/core/emit/erasure.wap) collects some checks before the remaining call. For a call shaped like `f(first(), check(), last())`, this can move a check ahead of an earlier argument. Treat this as a test hypothesis.

- Compare a mixed call with the same evaluations explicitly sequenced in source order. Observe output and the first failure. Include an earlier failing argument, a failing check and a successful check.
- Require each necessary computation to run exactly once and later effects to stay unreachable after failure. Where needed, bind retained arguments in order before dropping evidence.
- Check that a proof of a disjunction cannot select runtime data and that an existential proof cannot leak a witness. An explicit decision carrying evidence may select data.

## P1. Complete S8 through outcome tests

Exercise one predicate through execution, verification, subtype checking and imported code. Keep a single classification of proof evidence for typing and erasure. A bool consumed by a runtime branch must survive erasure.

| Case | Expected observation |
| --- | --- |
| `positive(5)` and `positive(0)` | Wasm returns yes and no respectively. Only the first positive claim closes by computation. |
| `a implies a` for arbitrary bool `a` | Identity proves the implication without evaluating `a`. |
| A predicate passed through a callback, alias or imported wrapper | A noncomputable dependency remains visible when runtime code demands its answer. |
| A finite domain with a noncomputable predicate | Finite enumeration alone supplies no decision for the predicate. |
| A predicate over a large finite domain | A proof by reasoning needs no exhaustive run. A search budget exhausted gives no mathematical verdict. |
| A test involving NaN | The runtime comparison follows the float rule. Rewriting must never turn that comparison into unrestricted reflexive equality. |

### A useful extension: certified decisions

Distinguish “no executable decision available here” from a mathematical undecidability result. Infinite domains rule out exhaustive enumeration but allow specialized algorithms.

For example, to decide whether some natural number squares to 2, check 0 and 1 and prove that every larger square is at least 4. Generalize to a predicate asking whether an input is a perfect square. Implement an integer square-root test in a library and prove that its answer agrees with the existential statement for every input.

Start with an explicit call to the verified predicate. Require the proof to cover both answers, including zero and large inputs. Only consider automatic selection if several libraries need it. Keep the executable algorithm independent of erased proof choices. This gives a concrete test of the boundary between reasoning and execution without adding a kernel primitive.

## P1. Optimize from measurements

Measure keyed instance lookup, context construction and effect propagation first. Recompute effects only for affected dependencies, treating mutually recursive functions together. Profile free-variable scans, normalization and definitional equality before adding caches. Any cache must respect the local context, metavariable assignments and environment changes. Compare cold and warm runs with identical verdicts.

## P2. Extend the checked fragment

Give priority to termination arguments, indexed families and dependent matches that turn opaque pure functions into checked definitions. Expose elaborated terms to metaprograms through checked constructors. Begin a compiler correctness argument with closed pure expressions, then calls and branches. Compare kernel evaluation and Wasm on the same inputs before proving preservation for each lowering rule.
