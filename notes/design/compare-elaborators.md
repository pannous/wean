# Elaborators compared: Idris 2, Lean 4, CakeML, Elm and Gleam

wap's goal (notes/audit/one-elaborator.md §0): typing writes each node's kernel term once,
TERM(n) = R_form(n)(TERM(children), Γ_n), one rule per form, inside one context telescope Γ; the kernel checks
the term when something asks; no second walk reads the typed program again. Proofs are exported to Lean as a second
opinion (notes/theory.md, "A second opinion"). This page asks what four other systems do with the same problems.

## 1. Idris 2

**Mechanism.** Surface Idris is desugared into TTImp, "TT plus implicit arguments, local function definitions, case
blocks, as patterns, qualified names with type-directed disambiguation, and proof search". TTImp is elaborated to the
core TT (quantitative type theory) by one checker: the type of the main function lives in TTImp.Elab.Check, its body
in TTImp.Elab.Term, and each construct's rule in its own file under TTImp.Elab.* (App, Binders, Case, Local, Record,
Delayed …). Every rule returns the core term and its type together; there is no later pass that reads typed syntax
and builds core terms from it. Holes `?x` and implicit arguments are metavariables in one unification state
(Core.Unify); unification problems that cannot be solved yet are postponed and retried, in Agda's style (Norell's
thesis). Ambiguous names and some applications are elaborated with "delay": the elaborator returns a metavariable
and re-runs that construct's rule later, once the expected type is known, and at most a bounded number of rounds.
Elaborated definitions are not re-checked by a separate small kernel; the elaborator plus Core's checks are trusted.

**Self-hosting.** Idris 2 is written in Idris 2 and "builds itself in around 90 seconds" (ECOOP 2021). Its bootstrap is
the compiler's own generated Chez Scheme (or Racket) source kept in the repository's bootstrap folder: build that,
then rebuild from Idris source. That is wap's seed in another form: a released artifact of the compiler, not a second
implementation.

**What wap can take.**
- One file per form, all against one declared checker signature. That is what R_form wants: `form_term`'s arms become
  the rule of each form, and the declared signature (Check.idr) is the only door. A reviewer can see that no reader
  outside the rules builds a term (check 1 of §0).
- Return term and type together from each rule. If wap's `typed_form` returned the TERM with the type instead of
  writing the type and later asking `term_of`, the bridge (`kernel_type`, `kernel_headed`, `value_headed` …) has no
  reason to exist: the rule that knows the form writes both at once.
- Delay is a metavariable, not a second walk. Where typing cannot decide a node yet, Idris hands back a placeholder
  and resumes that one construct. wap's analogue: a node whose TERM waits for a later fact holds a pending local in Γ,
  filled when the fact arrives, never a reread of the function.
- Holes as first-class metavariables are also Idris's interactive tool. A `?hole` in wap that prints its Γ and goal
  type would come free from the telescope.

**What does not fit.** QTT multiplicities and full dependent elaboration everywhere: wap's kernel fragment is the
pure functions; effects, unions, `any` and dispatch enter only by signature. Idris's trust in its elaborator is the
opposite of wap's small kernel.

Sources: https://arxiv.org/abs/2104.00480 · https://idris2.readthedocs.io/en/latest/implementation/overview.html ·
https://github.com/idris-lang/Idris2/blob/main/src/TTImp/Elab/Check.idr

## 2. Lean 4

**Mechanism.** Lean's elaborator is a stack of monads (CoreM → MetaM → TermElabM → TacticM). Each syntax kind has
an elaborator registered by attribute (`@[builtin_term_elab]`), taking syntax and an optional expected type and
returning an `Expr`, the kernel's own term type. There is one term language: elaboration output is already a kernel
term, possibly holding metavariables. The metavariable context (MetavarContext) stores each metavariable's local
context (its own telescope) and type, so every hole knows exactly the Γ it was made in. Postponement: when
`mayPostpone` is set, an elaborator that lacks information (the expected type's head is a metavariable) throws
`Exception.postpone`; `elabTerm` catches it, makes a synthetic metavariable standing for the pending syntax, records
it, and goes on. `synthesizeSyntheticMVars` later resumes those, with `catchExPostpone := false` so a resumed
elaboration cannot postpone again; a term elaborator postpones at most once. Type-class instances and tactic blocks
are also synthetic metavariables, resolved at fixed points (end of a declaration, `withSynthesize`). At the end,
`instantiateMVars` substitutes the solutions and the closed `Expr` goes to the kernel.

**Trust.** The kernel (C++, small) re-type-checks every declaration; the elaborator, tactics and macros are outside
the trusted base. External checkers re-check the same output: lean4checker replays `.olean` files through the kernel
from a clean environment (it catches declarations added with checking skipped); lean4export writes the environment
in a text/JSON format that independent checkers read: nanoda (Rust), Lean4Lean (Lean, with part of its soundness
proved), trepplein and kolla (Scala). The Lean Kernel Arena runs them against shared adversarial exports. The
reference manual's "Validating Proofs" page states the trust levels.

**Self-hosting.** Lean 4 is written in Lean 4; the repository keeps `stage0`, the compiler's generated C, as the
seed, and `update-stage0` refreshes it, the same pattern as wap-seed.lock.

**What wap can take.**
- Elaboration output is the kernel's term. Lean never translates "typed syntax" into kernel terms afterwards. wap's
  TERM fact written by `termed` is exactly this, and the bridges are what Lean does not have.
- Each metavariable carries its own local context. wap's Γ as frame state, pushed and popped where binders open and
  close, is Lean's LocalContext; making a binder's local once when it is bound is Lean's `withLocalDecl`. Copy the
  discipline: a pending node records the Γ it was made in, so filling it later needs no Γ rebuild (check 5).
- Postpone once, then decide. Lean's "resume cannot postpone again" rule is the guard against a fallback
  re-elaboration. wap should have the same law in code: a node is termed once; if its rule cannot finish, it holds a
  pending local and one resume at the function's close fills it or writes `Empty`. No third chance, no walk.
- Kernel re-checks, elaborator untrusted. A second pass by the kernel is not the forbidden "second walk": it reads
  terms, not syntax, and it is small. wap's kernel checking TERM on demand is the same split.
- One export format, many checkers. wap's Lean export is the second opinion; a stable, documented export (like
  lean4export) lets anyone write a checker, and an adversarial test set (like the Arena) pins the checker's refusals.
  Keep the export fully explicit (wap already writes `@`, levels and typed binders), and test that the export of a
  wrong proof is refused by Lean.

**What does not fit.** Lean's elaborator is huge (tactics, coercions, unification hints, do-notation) and relies on
backtracking (`observing`, `commitIfNoErrors`) in overload resolution; wap's principle "refuse, never guess" and the
small core argue against backtracking elaboration. Universe levels and definitional unfolding in isDefEq are more
than wap's fragment needs.

Sources: https://leanprover-community.github.io/lean4-metaprogramming-book/main/07_elaboration.html ·
https://leanprover-community.github.io/mathlib4_docs/Lean/Elab/SyntheticMVars.html ·
https://github.com/leanprover/lean4/blob/master/src/Lean/Elab/SyntheticMVars.lean ·
https://arxiv.org/abs/2403.14064 (Lean4Lean) · https://github.com/ammkrn/nanoda_lib ·
https://arena.lean-lang.org/ · https://lean-lang.org/doc/reference/latest/ValidatingProofs/

## 3. CakeML

**Mechanism.** The compiler is a function `compile` written in HOL4's logic and proved correct: the machine code it
produces behaves as the source semantics says. To get a binary of the compiler itself, CakeML uses two steps
(Kumar, Myreen, Norrish, Owens, POPL 2014; Kumar's thesis): (1) proof-producing synthesis, the "translator", turns
the HOL function `compile` into a CakeML program and proves a certificate theorem that the program implements the
function; (2) in-logic evaluation runs `compile` on that program inside HOL4, producing machine code together with a
theorem that it is the output of `compile`. The correctness theorem then applies to that output: the binary provably
implements the compiler. No unverified compiler, and no trusted build of the compiler, is in the chain; what remains
trusted is HOL4's kernel, the hardware model and the steps that write the bytes to a file. The compiler goes through
8 intermediate languages and targets 6 architectures.

**What wap can take.**
- A proof about the emitter covers the binary only when it is applied to the binary. Proving `emit` correct on the
  kernel's terms says nothing about wap.wasm unless wap.wasm is shown to be emit's output on the compiler's own
  source. wap's seed is already "the compiler compiled by itself"; the CakeML step is to state the seed theorem:
  the bytes of wap.wasm equal emit(TERM(compiler source)), checked by evaluation in the kernel (or in Lean), not
  believed.
- Translation as a certificate. CakeML never trusts that the program equals the function; the translator proves it
  per definition. wap's version: the term written by `termed` is the meaning of the node, and the emitter's proof
  speaks of terms; so the chain is node → TERM (by construction, one rule per form) → wasm (by the emitter theorem).
  Keep that chain short; every bridge between typing's types and the kernel's is one more link to prove.
- Evaluate in the kernel to discharge the last step. wap's kernel computes (counting.wap shortcuts); compute
  emit on a small program in the kernel and compare with the emitted bytes as the first end-to-end test of the
  plan, long before the whole compiler.
- Start the verified part small: CakeML's first bootstrap (2014) was a REPL to bytecode; the eight-language compiler
  came over a decade.

**What does not fit.** CakeML's whole compiler lives in the logic; wap's compiler is a wap program with effects,
writes and rules, mostly outside the kernel's fragment. HOL4's in-logic evaluation of a whole compiler takes hours
and a lot of memory; for wap, translation validation (check each compile's output against its terms, as CompCert
does for register allocation) may be cheaper than proving the emitter once for all.

Sources: https://www.cse.chalmers.se/~myreen/popl14.pdf · https://cakeml.org/ ·
https://www.sigplan.org/Awards/Dissertation/2017_kumar.pdf

## 4. Elm and Gleam (short)

**What the claims rest on.** Both have Hindley-Milner-style inference with no subtyping, algebraic types with
exhaustive `case`, no null, and failure as values (`Maybe`/`Result`). Elm adds managed effects: user code is pure and
the runtime performs `Cmd`s. "No runtime exceptions" is a property of the language design, not a proof: neither
compiler is verified, and there is no soundness theorem. Elm still crashes on stack overflow, `Debug.todo`
(refused under `--optimize`), comparing functions with `==`, and some JavaScript limits; Elm's own issue tracker
lists them. Gleam says "no exceptions" yet has `panic`, `todo`, `let assert` and `assert`, which crash the BEAM
process; the answer is Erlang's supervisors, not types. Gleam's compiler is written in Rust, not self-hosted.

**What wap can take.** Error messages: Elm's "compiler errors for humans" (the place, the code quoted, what was
expected, a hint) set the style wap already follows ("line 2:1: it > 0 is checked when the program runs …"). A
single elaborator makes that easier: the rule that fails knows its form, its children's types and Γ, so it can name
the reading and the fix without a later pass reconstructing context. And wap's honest version of the claim: list
what still fails at run time (division, `Fail`, unproved conditions) as Elm's tracker does, and let `--strict`
refuse them.

**What does not fit.** Simplicity by omission (no type classes in Elm, no macros in Gleam) is not wap's goal: wap
keeps every spelling and is proof-oriented.

Sources: https://elm-lang.org/news/compiler-errors-for-humans · https://github.com/elm/core/issues/377 ·
https://tour.gleam.run/everything/

## Top five lessons for wap, ranked

1. **The elaborator's output is the kernel term (Lean, Idris 2).** Neither has a pass that reads typed syntax and
   builds kernel terms afterwards; each form's rule returns term and type together. For wap: make `termed` at
   `typed_form` the only writer, and delete the bridges (`kernel_type`, `kernel_headed`, `value_headed`,
   `entered_type`) rather than keeping them beside it. This is §0's rule; both systems show it scales.
2. **Postpone once, as a placeholder carrying its own Γ (Lean's synthetic metavariables).** A node that cannot be
   termed yet gets a pending local recorded with the Γ it was made in; one resume at the function's close fills it
   or writes `Empty`, and a resumed rule may not postpone again. This is the concrete guard against a fallback
   re-elaboration and against per-node Γ rebuilds.
3. **One rule per form, in its own file, behind one declared signature (Idris 2's TTImp.Elab.*).** It makes §0's
   checks 1 and 3 reviewable by layout: a term writer outside the rules folder is visible in a diff, and
   `compiler-growth.sh` can count rules per form.
4. **The trusted base is the kernel plus independent re-checkers on a stable export (Lean, lean4checker, nanoda,
   Kernel Arena).** Keep the elaborator untrusted, keep wap's Lean export fully explicit and documented, and add
   adversarial exports (wrong proofs, skipped checks) that Lean must refuse, so the second opinion is tested to say
   no.
5. **A compiler proof covers the binary only by applying it to the binary (CakeML).** State the seed theorem:
   wap.wasm is emit of the compiler's own terms, checked by evaluation in the kernel or Lean. Start with the
   end-to-end check on a tiny program, and weigh per-compile translation validation against a once-for-all emitter
   proof before committing to the latter.
