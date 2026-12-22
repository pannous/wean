# Elaboration after S8

**Start with failed trials.** A program should elaborate identically if a rejected interpretation is never attempted. That one invariant exercises overloads, inference, effect summaries, kernel promises, obligations and diagnostics. Test it before optimizing any of them.

[One elaborator](one-elaborator.md) owns term construction, the shared binder context, removal of the second reading and Boolean reflection. S9 owns certificate reuse. This note assumes those contracts. It addresses work that can still happen repeatedly or leak between interpretations even when every accepted expression has exactly one term.

The source map below uses [05e05dc](https://github.com/pannous/wap/tree/05e05dca0933f0d3c817c673a3c7f108fefc135a/wap/core/analyze). Recheck the named functions at the S8 landing. A mechanism that has disappeared needs only its outcome checks. The risks are static findings, with no claim that a failing program has been reproduced.

## First three changes

| Order | Change | First files | Acceptance condition |
| --- | --- | --- | --- |
| 1 | Freeze a behavioral and cost baseline | `test/wap/`, `scripts/typed-once.sh` | Measure duplicate reasoning separately from kernel checking and from failed alternatives. |
| 2 | Give speculative work one rollback boundary | `calls.wap`, `holes.wap`, `types.wap` | Losing a candidate leaves no observable trace. Nested success disappears on outer failure. |
| 3 | Give obligations identity independent of messages | `dispatch.wap`, `types.wap`, `terms.wap` | Two instances at the same location can have different guard outcomes. Editing a diagnostic cannot change the program. |

Keep these as separate reviews. Changes 2 and 3 need no new language form, kernel axiom or change to the meaning of bool. Do not start by replacing Node, Term or the compiler pipeline.

## 1. Measure the S8 baseline

Use a worktree at the integration revision, the same seed, host and build flags for both measurements. Record the revision and seed. Compare the same set of known failures, without updating the baseline to make a run pass.

```sh
bash test/wap/run.sh --wait test/test_protocols.wap test/wap/test_overloading.wap test/wap/test_theory_overloads.wap test/wap/test_theory_elaborate.wap
bash test/wap/run.sh --wait test/wap/test_effects.wap test/wap/test_modules.wap test/wap/test_theory_verify.wap test/wap/test_certificates.sh
bash test/wap/run.sh --wait test/wap/test_self.sh
bash test/wap/run.sh --wait test/wap/ratchet_census.sh
```

Record ordinary compilation and verification separately. For each, include a tiny program, the same program with a law, a generic with two specializations, a proof-heavy module and self-compilation where applicable. Compare direct source and compiled imports. For verification compare certificates disabled, cold and warm. Report instructions per stage where supported, median elapsed time over five equivalent runs and peak memory. Do not inherit a wall-time threshold from another machine.

Instrument a disposable build. Count entered alternatives, committed alternatives, bodies opened by settled specialization, constraints retried, obligations created and discharged, effect graph vertices visited and declarations checked. Keep instrumentation outside outcome tests. Include the instance, node, rewrite generation and reason. A compiler-generated conversion is a new expression. A fresh kernel judgment is independent checking. Neither is duplicate elaboration.

If `term_of` survives, count actual fallback after `held_term` fails, including a rejected present TERM. The original probe counts missing facts. If the fallback is gone, retire that part of the probe. Refuse to report zero work on a failed run.

## 2. Make speculative elaboration atomic

The reference implementation has several partial checkpoints.

- [calls.wap](../../wap/core/analyze/calls.wap) uses `readings_typed` and `reading_typed` for alternative groupings, buffers some notes, and uses `trial_taken` and `trial_undone` for conformance. The latter restores selected instance, refusal and hint state.
- [holes.wap](../../wap/core/analyze/holes.wap) uses `Found`, `kept_if` and `back_to` for term and level answers, delayed equations and binder scope. [letters.wap](../../wap/core/analyze/letters.wap) can retain a successful answer via `settled_since`.
- [types.wap](../../wap/core/analyze/types.wap) also tries library laws. The active frame, global obligation collection and kernel environment can outlive a call. Audit which writes actually escape.

**First patch.** Wrap one alternate grouping in a checkpoint. Start with a debug comparison of live state before and after a discarded attempt. Include a successful lookahead that is discarded, a normal mismatch and an exception. Compare reachable semantic contents. A growing arena with no reachable references is harmless. A retained answer for an outer unknown is observable.

**Second patch.** Compose existing trails under one mark per attempt. Buffer diagnostics and new obligations. Delay publishing declarations, promise fulfillment and reusable cache entries until the outermost commit, or use an environment overlay where a trial needs its own declarations. Restore previous mode values on every exit. An inner commit transfers its writes to the parent trial. Only an outer commit can make `answer_kept` permanent. Preserve occurs checks, level checking and coinductive conformance within a trial.

**Third patch.** Move protocol trials and library-law trials behind the same boundary. Delete the disconnected manual restoration paths once all clients use it. Keep the no-choice path free of whole-environment copies.

**Discriminating programs.** Let one candidate infer the element type of an empty list and then fail on a later argument. Another candidate needs a different element type. Compare the winning program alone, with the loser first, with the loser last and through an import. Repeat with a candidate that creates a subtype check, a protocol dependency and an inner successful trial before it fails. Assert the same result, effects, verification dependencies and absence of stray hints. For a genuine ambiguity require both alternatives, independent of order.

## 3. Make one obligation belong to one use

[dispatch.wap](../../wap/core/analyze/dispatch.wap) builds a warning string in `obliged`, deduplicates by that line and argument, and searches again in `obligations_held`. [terms.wap](../../wap/core/analyze/terms.wap) records settled lines. [types.wap](../../wap/core/analyze/types.wap) consults them when replacing calls. The argument check matters. A shared location alone does not demonstrate a bug.

Allocate a run-local obligation ID at creation. Store it on the consuming conversion or call. Its record owns the instance, argument slot, required predicate, captured arguments, valid path premises, source span and disposition. Two rewritten uses with different premises get distinct IDs. If a node is cloned, explicitly preserve the same use or issue a fresh ID. Keep proof reuse separate and require equivalent closed goals and dependencies for reuse.

Migrate one producer and every consumer together. In a diagnostic build compute both answers and investigate disagreements. Then drop `s.settled` as a list of strings, global scans by message and any semantic dependence on rendered warnings. Keep user-facing deduplication at reporting time.

**Probe.** Call a generic helper at a single internal conversion site with a known positive value and with an unconstrained integer. Feed the second call zero. The first call can discharge its guard. The second must still fail before it uses the narrowed value. Repeat with shadowed names, the opposite call order, two calls on one source line, and a mutation that invalidates a prior bound.

## 4. Settle specializations once

[letters.wap](../../wap/core/analyze/letters.wap) has provisional instances in `deferred_typed`, substitutions in `all_settled`, a second identity test in `distinct_instances` and call redirection in `settled_everywhere`. A fast lookup during S7 does not settle which instances are equal.

1. Write down the equivalence used by `same_instance`, `distinct_instances`, emission and module import. Compare them on a generic selected only by its result, two proof arguments for the same proposition, two value indices and two universe instantiations.
2. Keep a provisional handle while arguments are open. At settlement intern by declaration identity and the substitutions that affect the declaration, including result-only letters and relevant indices. Compare structures on hash collision. Ignore proof identity only under justified irrelevance. Preserve proof dependencies per use even when code is shared.
3. Redirect uses through a single resolution table. Keep the existing final traversal for unrelated representation work such as boxing. Delete duplicate equality scans and name reconstruction only for settled calls. Run-local handles cannot serve as persistent certificate keys.

**Gate.** Two calls whose holes settle alike share a final target. Different result types or different relevant indices cannot share by accident. Count duplicate body elaborations separately from intentionally shared Wasm code. Keep the current unused-empty-list default until a language decision changes it.

## 5. Wake only blocked work that can progress

In [unify.wap](../../wap/core/analyze/unify.wap), `answered` calls `problems_retried`, which retries queued term and level problems. Benchmark N independent suspended constraints with N answers, then a chain where each answer exposes a new dependency. Use N of 16, 64 and 256. If retries are negligible, retain the simple queue.

Otherwise register each blocked equation against the unsolved term and level holes it actually reads. Wake it once per change, recompute dependencies after substitution, and remove old registrations. Roll back registrations with the trial. Preserve a deterministic final check for unresolved constraints and an explicit fallback for dependencies that cannot be tracked. Compare solutions and error locations against full retry. On independent equations the retry count should grow linearly with N.

## 6. Reuse effect summaries at the right granularity

[effects.wap](../../wap/core/analyze/effects.wap) caches a join against `s.finished` and groups joinable functions. First measure total vertices visited as unrelated functions finish between queries. Reuse the existing recursive groups. Add reverse edges only if repeated global joins dominate.

A changed body, resolved callback, settled guard or changed call edge invalidates its group and affected callers. Recompute recursive groups when edges change. An unknown callee cannot justify purity. Check all answers against a full recomputation in a diagnostic build, including a removed Fail effect and an introduced State effect. Keep logical admissibility separate from runtime executability for Noncomputable. Gate on unchanged verdicts and a measured gain on representative builds.

## 7. Separate the disposition of a declaration from its dependencies

At `instance_entered`, distinguish waiting for a dependency, checked definition, opaque signature, runtime-only exclusion and rejection. Keep the reason where a translation fails. A proof gap, classical axiom or assumed subtype guarantee is a dependency of a judgment. Track it separately from whether the function has executable code. Project these facts into existing reports and census counters before changing storage.

Measure checked definitions over eligible pure instances. Define eligibility before translation and publish exclusion counts. A failed translation cannot improve the fraction. Vary import order, certificate warmth and one changed dependency. Reports of axioms and open proofs must agree with fresh checking. Use S9's existing certification path.

## 8. Make one call survive all consumers

Trace a call through [typed rules](../../wap/core/rules/typed.wap), [erasure](../../wap/core/emit/erasure.wap) and [module export](../../wap/extensions/wasm/modules.wap). Preserve the selected instance, argument evaluation order, defaults, inserted conversions, proof positions and guard obligations. Reuse the node's settled facts. Introduce a new data structure only if different consumers still reconstruct inconsistent answers.

Try `send(mark(1), n, assert(n > 0), mark(3))` twice, first with 2 and then with 0. Append each marked digit to a global trace. The trace must be 131. A trace of 13 exposes an early check. A trace of 1313 exposes a lost check. Compare optimized, ordinary and imported runs. If erasure reorders effects, bind required computations in source order before projecting away proof slots. Preserve lazy arguments.

An ordinary build need not run proof search. Keep necessary checks if no validated evidence is available. If a proposed operation has no runtime guard, such as a quotient lift, settle its admission policy explicitly before relying on an unchecked law. Verification must never silently change which implementation the build selected.

## Integration order and stopping rule

Start with 1. Work on 2 and 3 independently with an agreed ownership rule for speculative obligations. Start 4 once rollback is stable. Steps 5 and 6 are conditional on profiles. Step 7 can start as measurement alongside 1. The trace test in 8 belongs in the baseline, and its implementation can proceed independently of optimization.

For each landing report the old path removed, remaining exceptional path, outcome comparisons, changed failure set, stage costs and peak memory. Keep a control case with no proofs. Stop when a losing interpretation is invisible, each settled call has one meaning, every removed check has a justification and repeated work is measured and bounded. A smaller source file alone cannot establish those properties.
