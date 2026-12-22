# Extensionality, univalence, and Cubical Type Theory for wap  

A design note: where wap already stands on equality, why Cubical Type Theory is not the kernel, and which  
layered paths keep systems and resource concerns honest beside a small Lean-4-style CoC.  

## 1 Context: extensional vs. intensional equality  

Extensional equality equates things by what can be observed of them: pointwise equal functions, quotient classes,  
equivalent types. Intensional equality also cares how a term is built and how it reduces.  

The practical critique of a purely extensional or observational type theory is that it erases concrete  
computational structure: runtime complexity, resource use, side effects, and the representation choices that matter  
for systems and embedded code. Two algorithms can be extensionally equal and still differ in cost, footprint, or  
machine behaviour.  

## 2 Where wap stands today  

### Not univalent (and incompatible with univalence)  

The kernel in `notes/coc-plan.md` follows Lean 4's Calculus of Constructions: intensional Martin-Löf type theory  
with definitional Axiom K (UIP) and definitional proof irrelevance in the impredicative `Prop` universe  
(features 1–3 and 6.3–6.5; the K property for `Equal` in iota, 6.4).  

Univalence contradicts Axiom K. For example `bool ≃ bool` has at least two distinct equivalences, `id` and `not`;  
under univalence those would give distinct paths `bool = bool`, while K says every equality proof is `refl`.  
Univalence therefore cannot be added as an axiom without breaking the intended model and soundness argument of  
§10.1.  

### Where wap is already protected  

- No univalence, and no equality reflection: propositional equality is `Equal` with `refl`; definitional equality  
  is the kernel's conversion only (6.5).  
- Classical and extensional axioms are explicit and auditable: `proposition_extensionality` and `quotient_sound`  
  in the prelude, with derived `function_extensionality` resting on `quotient_sound` alone (6.6); reports name them  
  via `axioms of`; `! Classical` is `Noncomputable` (`wap/types/effects.wap`, `EFFECT_ALIASES` in  
  `core/analyze/effects.wap`); `use constructive` refuses proofs that rest on excluded middle or choice  
  (`notes/coc-plan.md` §13).  
- Surface `===` is the strict structural test, field by field, with no conversion and no program `equals`  
  (`notes/coc-plan.md` §13).  
- Generics are non-parametric: a generic may inspect its type argument, so free theorems that assume otherwise are  
  false (`notes/parametricity.md`).  
- Unproved obligations degrade pragmatically: a run check with effect `Fail`, or a law that stays `Tested` rather  
  than `Proved` (3.9, 9.3, 9.6).  

### Where the "too extensional" critique still hits  

- `function_extensionality`, proof irrelevance, and quotients (`wap/types/quotients.wap`) equate by behaviour and  
  erase representation and cost: an `O(n log n)` sort and an `O(n²)` sort that agree on every input are the same  
  function; timing and the carrier footprint of a quotient value are invisible to equality.  
- The strict kernel/runtime split (`notes/coc-plan.md` §6.8, §10.1) plus the classical set model leave an  
  executable-correctness gap: a proof about mathematical `int` does not by itself establish that a wrapping machine  
  word obeys the same equation: a law over words speaks of its wrapping (`notes/coc-plan.md` T8).  
- Resource bounds are outside the types. `decreasing m` proves termination by a falling measure, not cost (9.3;  
  `notes/coc-t5c-measures.md`). `Allocation` is inferred (`wap/types/effects.wap`) but is no effect of the theory:  
  building a value is pure (9.1). The native bump-style linear memory never frees texts or lists  
  (`notes/native.md`).  
- World and systems effects (`IO`, `FFI`, `Async`, `Unsafe`, `Div`) collapse to opaque computation types  
  `Eff(e, T)` (9.2): the theory knows `pure`, `bind`, and a non-returning member, and nothing about what the world  
  does.  

## 3 Why wap should not switch to Cubical Type Theory  

Cubical Type Theory treats equality as a path `I → A`, gives computational transport and a computational  
univalence map `ua`, and hosts higher inductive types (including native quotients) with defined computation rules.  

The practical catch remains even when the cubical engineering is mature: transporting an algorithm along `ua`  
naively converts back and forth at runtime. Fast implementations are still written by hand; what mainly travels  
is proofs.  

Two core trade-offs do not disappear with better cubical tooling:  

1. **Univalence vs. Axiom K and proof-irrelevant `Prop`.** Wap's zero-cost proof erasure and simple equality  
   pattern matching rest on definitional proof irrelevance and the K property. Univalence refuses that package.  
2. **Extensionality vs. machine cost and representation.** Paths and equivalences still equate by structure of  
   types and behaviour of functions, not by cycles, bytes, or MMIO layout.  

**Posture:** keep the small Lean-4-style kernel. Most of the useful representation-migration and proof-transport  
work comes later as ordinary `Equiv` libraries and elaborator transfer tactics, without making univalence a kernel  
rule.  

## 4 Concrete paths forward (layered ecosystem beside the small kernel)  

1. **Close the machine-semantics gap.** Wrapping `i64` / `i32` machine words stand beside the exact  
   `int` (`notes/coc-plan.md` T8). Add fixed-layout systems structs (offsets, alignment, bitfields,  
   volatile / MMIO) checked by SMT and bit-vector provers.  

2. **Make memory and resource effects enforceable.** Stop treating `Allocation` as pure for systems and embedded  
   profiles (for example a `! NoAlloc` claim). Evolve `notes/native.md` from bump-only allocation toward arenas,  
   regions, or affine ownership that can free.  

3. **Intensional cost layer.** Extend `decreasing m` into optional step and allocation bounds, discharged by  
   arithmetic provers, so extensionally equal functions may still carry distinct complexity proofs.  

4. **Systems and stateful verification outside the CoC kernel.** Adopt  
   `notes/design/state-passing-terms.md` so `State` becomes ordinary pairs in proofs. Keep `IO`, `FFI`, `Async`,  
   and `Unsafe` out of the kernel; check them with specialized `wap verify` protocol and ownership checkers.  

5. **Stratified, auditable extensionality.** Keep `use constructive` and `axioms of` as first-class audit gates in  
   a multi-solver stack: CoC kernel and Lean export for mathematics, SMT for bit-level and resource bounds,  
   `Tested` / `Fail` for practical checks that are not yet proved.  

## References  

| claim | source |  
|---|---|  
| Lean-4-style CoC kernel, Prop, K, proof irrelevance | `notes/coc-plan.md` §6, especially 6.3–6.5 |  
| what the kernel deliberately omits | `notes/coc-plan.md` §6.8 |  
| set model and consistency argument | `notes/coc-plan.md` §10.1 |  
| `proposition_extensionality`, `quotient_sound`, `function_extensionality` | `notes/coc-plan.md` §6.6 |  
| classical axioms, `use constructive`, `===` | `notes/coc-plan.md` §13 |  
| `Eff(e, T)`, Allocation as pure in the theory, `decreasing m` | `notes/coc-plan.md` §9.1–9.3 |  
| T8 machine words and exact int | `notes/coc-plan.md` T8 |  
| executable vs. logical correctness | `wap/proofs/soundness.md` |  
| non-parametric generics | `notes/parametricity.md` |  
| native bump allocation, no free | `notes/native.md` |  
| effect vocabulary | `wap/types/effects.wap` |  
| library quotients | `wap/types/quotients.wap` |  
| State as state-passing terms | `notes/design/state-passing-terms.md` |  
| kernel file map | `notes/theory.md` |  
