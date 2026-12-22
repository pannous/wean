# One elaborator: the program typed once  

Read on main 092fd55c9's tree (main e3320449e plus the case-closed-values fix). Line counts are `wc -l`; costs are  
estimates from reading, measured on the branch that builds each step. "R1"-"R5" are notes/audit/2026-11-29.md's  
rewrites; "simplify N" is item N of notes/audit/architecture-simplify.md.  

**The goal.** Typing types each function once. Where it reaches the kernel's fragment, it writes the kernel's term as  
the fact on the node. The kernel checks that term when something asks for it: a law, an obligation, `verify`,  
`effects of`. No second walk reads the typed code again.  

**Today.**  
- Typing ends, then `s.typed_all = yes` (core/analyze/types.wap:283).  
- `instances_entered` walks every instance (types.wap:285; core/analyze/terms.wap:54-60).  
- `term_of` reads each typed body again as a kernel term (terms.wap:415-1030, about 600 lines), and the kernel checks  
  that.  
- The bridge between typing's types and the kernel's:  
  - `kernel_type` (core/type_notation.wap:438)  
  - `kernel_headed` (terms.wap:293-313)  
  - `value_headed` / `kernel_value` / `kernel_settled` (terms.wap:1030-1033)  
  - `entered_type` (:287), `kernel_signature` (:157), `definition_of` (:356)  
- Census (test/census.txt:3299): 2,457 instances are defined in the kernel and 6,188 assumed.  

**Out of scope.** The proof kernel does not type effects, `any`, unions or dispatch. Such a function is typed once by  
typing and enters the kernel only by its signature, as an assumption. The kernel's fragment is the pure functions  
whose types have the kernel's shape.  

## 0. The one rule for S7  

**TERM(n) = R_form(n)(TERM(children), Γ_n).** Γ_n is typing's context at the node as one telescope:  

- the function's parameter locals;  
- its own instance as a promised constant (recursion);  
- each binder whose scope holds n (let, loop, pattern, lambda parameter);  
- one premise local per test that decides n's arm.  

Typing pushes a binder where its scope opens and pops it where it closes: the places that already change  
`f.variables`, `f.present` and `s.known`. A binder's local is made once, when it is bound.  

R_form is `form_term`'s arm for n's form (core/analyze/terms.wap:458-469), reading children only as facts. A child  
without a TERM leaves n without one; a jumping child is `Fail`. The one writer is a wrap at `typed_form`  
(core/analyze/types.wap:380), `termed`, which gives every node leaving typing a TERM or `Empty`, rewritten nodes  
included. Nodes built after typing (conversions, `arm_as`, raising arms, tested reads) call `termed` too. A function's  
close writes `λ params. TERM(body)` as its definition and as the TERM of its `Fn` nodes. `definition_of` compiles the  
own-call variable into the recursor, term to term, never at a read.  

Under the rule these go:  
- `with_call_term`, `with_case_term`, `with_parts_term`, `with_closed_term`, `built_termed`;  
- `reading_typing` and per-node `known_under`;  
- `binder_locals` / `binders` and `before`;  
- `own_calls_read` and `callees_entered` in `held_term`.  

A proof node (`by`, a chain, a settled call) holds a promised proof that verify pulls.  

**Each S7 branch is reviewed against these checks:**  
1. No arm of `form_typed` and no reader gains a term writer. The writers are `termed` and the function close.  
2. Every node leaving typing, or built after it, holds TERM or `Empty`.  
3. `form_term` reads children through `held_term` only, never `term_of` on a child without a fact.  
4. A name's TERM is the local made when it was bound. No reader enters a fresh local for a name typing bound.  
5. Γ is built once per scope. No rebuild per node (`reading_typing`, `known_under`, instance scans, `effects_joined`).  
6. Typing makes only binder locals. Promise, purity and effects are answered once, at pull.  
7. TERM goes on nodes of one instance's Define only, never on a node two instances share.  
8. Walked counts go only down, measured against the branch's own base. Verify verdicts on the laws, proof, subtype  
   and int pages stay the same.  
9. The "type and typed rules" stage on the self-compile is measured and reported in the merge message; until the one  
   elaborator is done it holds no landing (speed comes after).  
10. Core lines are net ≤ 0, apart from the one-time `termed`/Γ introduction.  

**Order to the walk's deletion:**  
1. Typing's cost: under `x.typing`, `lambda_term` leaves the purity gate (`changes_in_place` over `effects_joined`,  
   terms.wap:498) to pull, and `called_term` keys its instance lookup (terms.wap:676).  
2. Γ as frame state.  
3. One `termed` at types.wap:380.  
4. Builders after typing call `termed`.  
5. The function close writes the Fn and Define TERM.  
6. Recursion compiled in `definition_of`.  
7. Proof nodes promised.  
8. `held_term` without `callees_entered`.  
9. Delete the walk, then the bridges.  

## 1. State on main  

| step | what | state | evidence |  
|---|---|---|---|  
| R1 1a | kernel equality no longer takes a subtype's parent for it | **done**, but not by an exclusion | The arm stands (core/analyze/fits.wap:298). A subtype is now `Defined(Subset(parent, holds))` (type_notation.wap:380, :389-397), so the kernel holds a `list<int>` apart from a `list<nat>` (fits.wap:296-297). |  
| R1 1b (a) | a collection whose parts narrow is a checked copy | **open** | `Narrowed` is not among the item conversions that make a list (fits.wap:293). `parts_as_they_are` takes only Same or Wrapped (fits.wap:67-81). |  
| R1 1b (b) | a written `as` between list types copies | **unclear** | No subtype list-copy path. `as_read` covers declared reads only (core/analyze/calls.wap:459-468). The test lines are not in reds (test/test_subtype_lists_wanted.wap:26-27, :42-45); to be run. |  
| R1 1b (c) | a list literal's items read at the wanted item type | **done** | core/analyze/data.wap:79, `held_as` :93 |  
| R1 1b (d) | a function changing a list it receives refuses a list of a subtype | **open** | Nothing in `effects_written` (core/analyze/effects.wap:83-92) or `claims_checked` (:521). Four subtype_lists lines left in reds (test/reds.txt:420-423). |  
| R1 2 | a subtype is the kernel's subset structure | **partly** | Kernel side done: `Subset` (type_notation.wap:240-261), a subtype applied to its letters (:384). Typing side open: `kernel_type` strips a subtype to its parent (:438); `TYPES.narrows` (:362, :454) and `TYPES.subtypes` (5 uses) remain; the condition still enters apart (terms.wap:1038-1059, :1114). |  
| R1 3 | a function type is the kernel's curried Π | **open** | Typing builds an and/none Π (type_notation.wap:39-40, :506). `kernel_pi` / `lists_parameters` / `parameters_pied` tell the two apart (:512-529, :581). `kernel_headed` reshapes it (terms.wap:309). calls.wap reads arity through `function_parts` (:660, :699, :851, :1146). |  
| R1 4a | a family applied to values is a kernel application | **partly** | The head is applied in the kernel's way (type_notation.wap:846). A value argument is still a word of its text: `index_term` (:826-829), `function_word` (:835). `family_term` reads values as terms (terms.wap:244); `case_index` reads closed values as terms (types.wap, case-closed-values). |  
| R1 4b | a letter is a kernel parameter | **partly** | Inside a definition, letters are binders by the kernel's abstraction (core/analyze/letters.wap:228-247, `instantiated_all` :203-225). In a written type, a letter is still a word found by its text (type_notation.wap:413, :619-621; `under_letters` matches `type_text`, letters.wap:245). |  
| R1 4c / simplify 4 | one unifier | **mostly done** | `letter_values` and `bound_unify` are gone. `bound_into` feeds `unified` (letters.wap:274, core/analyze/unify.wap:22). `adapted` (letters.wap:278-311) is still a walk of its own for conversions. letters.wap is 400 lines, unify.wap 145. |  
| simplify 4.1 | a record enters as a block when declared; `Fill` leaves the kernel | **done** | `records_added` enters each enum as its block (core/analyze/inductives.wap `enums_entered`); a record's word, a subtype's holds and core's int are promised their declaration, which keeps them (kernel/environment.wap `promise`, `promises_kept`); `declared_together` stays as the kernel's one entry of a mutual block |  
| simplify 4.3 | the bridges go; a type is read once | **open** | the bridge list above |  
| R5 | a conversion is a declared function | **partly** | Only Read calls declared functions (`@read`: wap/types/prelude.wap:167, :205, :251, :260; wap/types/quotients.wap:18). Same, Boxed, Wrapped, Subtyped, Narrowed, Settled, Checked, Adapted and Held are typer arms (fits.wap:225, :237-300), and `repacked` hard-codes them (fits.wap:372-377). |  
| R2 (verify) | one elaboration, two judges | **done** | verify types once (wap/prove/verify.wap:56, :64). Each law runs alone with its own trap (wap/extensions/native/run.wap:366-389). The disagreement verdict exists (wap/extensions/native/driver.wap:82, :321). |  
| R2 / simplify 2 | the kernel judges on demand, pulled | **open** (t4e-port is designing it) | Eager tail: types.wap:283-288. Over all functions again: calls.wap:50 (`axioms of`) and effects.wap:475 (`effects of`). |  
| simplify 1 | a subtype's condition is one named function, made where the type is declared | **open** | It is still a Node bound again at each reader: `written_bound` / `lambda_body` (core/rules/typed.wap:60-70), `condition_function` per use (core/analyze/dispatch.wap:341-346), `conditions_computing` (effects.wap:533), TESTED (core/analyze/conditions.wap:100). |  
| "a proposition?" | one answer | **open** | Typing's `in_prop` / `is_prop` (type_notation.wap:913-915) against the kernel's `is_proposition` (wap/kernel/typing.wap:191). `is_statement_written` is syntactic (:806). Erasure reads typing's answer (core/emit/erasure.wap:49, :86-87). |  

## 2. Steps in order  

Core and kernel costs are net lines, rough. Each step builds itself and lands alone.  

1. **S1 Condition as one function** (simplify 1)  
   - What: lowering hoists `T where c` to `Define(T·holds, [deps…, it: T], c)` beside the type. A check is a call; the  
     kernel's `T·holds` is that function's constant.  
   - Core: −120 +25. Kernel: 0.  
   - Risk: low-medium. A condition reading earlier parameters takes them as parameters (DEPENDS_AT lists them). A  
     generic condition becomes a generic function.  
2. **S2 Pulled** (R2 / simplify 2)  
   - What: drop the loop (terms.wap:54-60). The roots pull: obligation, law, `by`, a type reading a value, `effects  
     of`, a `!` claim, exports. `typed_all` stays as "typing is done".  
   - Core: −10 +15. Kernel: 0.  
   - Risk: low; what changes is when, not what.  
   - Measure: the self-compile's instructions; the census's defined/assumed counts move to "pulled".  
3. **S3 Subtypes typed in the subset shape** (R1 2 rest, R5's subtype arms): **done**  
   - Into a subtype: narrowed_call (dispatch.wap) calls condition_function, checked or obliged. Out: erased.  
   - narrowed_type reads the kernel declaration. The change rule is SHARED_AS (fits.wap, effects.wap).  
   - kernel_type keeps its strip: a value type whose condition reads a value outside its binder's scope is read as its  
     parent, as the kernel has no variable there to state the condition with (sound, it only weakens).  
   - Subtyped stays in `conversion()`: it is the `<` alias (`type Color < int`), which the kernel does not hold equal  
     to its base. Narrowed stays: one way for shapes, union and optional parts, and condition subtypes alike.  
   - What: `kernel_type`'s strip (:438) and `TYPES.narrows` go; `narrowed_type` reads the kernel declaration. Into a  
     subtype is the call of S1's function, checked or left as an obligation. Out of one is the projection, erased.  
     Subtyped and Narrowed leave `conversion()`.  
   - Core: −35 +40. Kernel: 0.  
   - Risk: medium; every subtype-typed name's term changes, the run does not. Needs S1.  
   - Before it, its own step (R1 1b d, the change rule): a list<S> fits list<T> only where it is never written; each  
     refusal's fix-it is `as list<T>`. Typing records a pending (call, callee, position) where it accepts one, and one  
     check after effects, beside claims_checked (types.wap:287), reads them:  
     - a parameter: the callee's written position, effects.wap:51-52 and :306-326 (about +10);  
     - a local name: effects' sources path, :376-381 (about +6);  
     - stored away: refused at the store, a typing check (about +4);  
     - a function value: refused unless its type's claim leaves out State (about +4).  
     - Core: about +24. Kernel: 0. Owner: wap-worker.  
4. **S4 Curried function types** (R1 3)  
   - What: typing builds `pis`. `PARAMETERS_WORD`/`NO_PARAMETERS_WORD`, `kernel_pi`, `lists_parameters`,  
     `parameters_pied` and `kernel_headed`'s reshaping go. calls.wap reads arity through binders.  
   - Core: about −60, about 60 lines in calls.wap touched. Kernel: 0.  
   - Risk: medium-high; it is the hottest path, and `fn<…>` keys and the emitter's function layouts read the and-list  
     (type_text :581).  
5. **S5 Letters and family values as kernel terms** (R1 4a, 4b)  
   - What: a written letter is the definition's binder when the signature is read, not a word matched by text later.  
     A family's value argument is the value's term wherever typing reads it (`index_term` keeps whole numbers and  
     function names only, until S7).  
   - Core: about −30. Kernel: 0.  
   - Risk: medium. `place_function` (terms.wap:268) picks a function instance by its family place; it stays a  
     typing choice written as a term.  
6. **S6 Records as blocks at declaration** (simplify 4.1)  
   - What: `records_added` (types.wap:251) enters each enum as its block; `Fill` and `declared_together` leave the  
     kernel; the four on-demand entries go.  
   - Core: about −20. Kernel: about −40.  
   - Risk: medium; mutual records need one block group at declaration.  
   - **Done**: records enter as blocks in `records_added`, and the words typing names before their block are promises the block keeps; `Fill` is gone.  
7. **S7 Typing writes the term** (the one elaborator: simplify 4.3, "what the plan misses" 1)  
   - What: for a node in the kernel's fragment, `typed_form` writes the kernel term it typed as a fact (TERM) next  
     to TYPE. `term_of`'s walk becomes a read of that fact; `definition_of` reads the body's fact.  
     `value_headed`, `kernel_headed`, `kernel_value`, `kernel_settled`, `entered_type`, `waiting` / `s.waiting`  
     and `typed.done`'s wait go.  
   - The kernel checks the term when pulled (S2), so a function is typed once and checked at most once.  
   - Core: −400 +120. Kernel: 0.  
   - Risk: high; it needs S3-S5 so the fact's type is the typing type. Land it one form at a time (literals and  
     variables, calls, lambdas, match, if), the remaining forms still going through `term_of`, until it is empty.  
   - Requirements from S8 (bool statements), each a red line in test/reds.txt:  
     - A proof body of a bool statement is read by the kernel. `law bool_self_implies(a: bool): a implies a := h =>  
       h` and `doubly_negated` (assume → a function value) state a kernel Π over the parameter's variable  
       (`a == yes -> a == yes`); a function value's own type cannot meet it (function_values.wap adapted_name  
       refuses a type holding a variable). The lambda is the kernel's λ, checked against the Π  
       (test_theory_verify: "a bool implies itself…", "assume a: p, then assume the opposite…").  
     - An `or` between statements in a type's place reads as its bool term. `A or not A` of a bool A stays the  
       code block `{ held = A; If(held, held, not A) }`, which a result's place reads as a record literal  
       (test_proposition_refusals_wanted: "excluded middle needs no use").  
   - Delete list: the sites `term_of` still walks, by form, with the old path each takes and its owner. Counts are  
     distinct sites over the laws program and the proof, subtype and int pages (scripts/typed-once.sh, with each  
     node's form recorded). Most are in the library: texts.wap, floats, nodes, prelude, lists. A form is done when  
     its TERM is written at typing and its arm leaves `term_of`.  
     | Form | Sites | Old path in terms.wap | Owner |  
     |---|---|---|---|  
     | Call | 53-263 | chain_term, by_term, recursive_called, items_called, binder_called, called_term, settled_term; kernel_called (a call of an `@kernel` word: its constant, no purity judgement); case_term with parameters | typing writes it for a call of a function or a kernel word whose arguments hold theirs (types.wap `with_call_term`, terms.wap `call_read`); a family's constructor with letters: fable-match |  
     | Symbol | 56-223 | binder_term (parameters), refl_term, function_named, case_term with letters | typing writes it for a parameter, a function's name as a value and `refl` (types.wap `with_term_read`); fable-match (a constructor with letters) |  
     | Symbol, a let's or loop's name | in the above | block_term and the loops' locals | int-split, on worker-5's rule for locals (one helper, types.wap with_binder_made, terms.wap binder_entered) |  
     | Block | 1-7 | block_term | int-split, with lets |  
     | Prim | 14-31 | row_term, found_term, inside operator bodies over parameters | wap-99, after parameters (s7-prim-text) |  
     | Case | 1-25 | choice_term, match_term, truth_arm | fable-match, after the match arms step |  
     | Fn, a lambda | 1 | lambda_term | fable-match, with a lambda at a family's value place, after calls and parameters |  
     | List | 0-6 | list_term; a literal of closed items holds its TERM | wap-memory |  
     | Key, a record literal | 2 | instance_term; one of closed fields holds its TERM | wap-memory |  
     | Get | 1 | field_term | worker (closed records: s7-field-term) |  
     | Text, a type as a value | 2 | denoted_term | wap-99 (s7-prim-text) |  
     When the table is empty, the walk goes, and with it `value_headed`, `kernel_headed`, `kernel_value`,  
     `kernel_settled`, `entered_type`, `waiting` / `s.waiting` and `typed.done`'s wait.  
   - **Calls and variables** (the forms after literals and closed enum cases):  
     - What TERM means: a node's kernel term at its typing type, its subset read-out included (`called_term`'s  
       `read_out`, `argument_headed`), in the context of the binders around it. It is data on the node; typing enters  
       nothing into the kernel.  
     - A variable's TERM is the raw local of a parameter of the function whose body holds it, from that typed  
       function's own checker (`parameters_locals`); entering the function abstracts over these same locals.  
       `read_out` stays at the read, so a subtype parameter still reads as its parent's value. A let's, a loop's  
       and a pattern's name holds the local typing made on that checker (types.wap `with_binder_made`), which the  
       reading enters (`binder_entered`); lambda parameters get no fact: their reader makes their locals while  
       reading (`Entering.under`, rereads).  
     - A TERM holding a local, a variable's or a call's built from one, is read only where it was made: the  
       reading's binders hold that place and its checker is the one the fact was made on. Elsewhere (another  
       instance of a shared body, a generic typed again, a recursion's reread) `term_of` walks. A closed TERM is  
       read anywhere. Such a TERM is written only on nodes of one instance's own Define (`typed.define`, refitted  
       per instance), never on a node two instances share; a generic function called at two types inside a law  
       tests it.  
     - A lambda's TERM is the next form: written only where it is typed against an expected function type. A  
       lambda at a family's value place has none yet and stays with `term_of` (red: test_theory_logic "Exists  
       eliminates into Prop only").  
     - A call's TERM applies the callee's constant to the arguments' TERMs. That constant is the callee's  
       declaration where it is entered, else a promise of its name (`instance_key`) at its kernel type, the S4 Πs  
       of its signature. A call missing an argument's TERM writes none. So do a call of its own recursion  
       group (`recursive_called`) and a call whose term the provers give (`settled_term`, `kernel_called`,  
       `by_term`): those stay with `term_of`, since builds prove nothing.  
     - Where the purity gate sits: at pull, never at typing. When the kernel enters a definition  
       (`instance_entered`), it enters the promised constants its term names. A definition whose term names an  
       acting constant (`computes_unknown` and not `ends_pure`) is assumed, as `called_term` decides today.  
       Typing is done by then, so the effects are joined over every function and the purity answer is final.  
     - Why it stays sound with S2 lazy: a TERM on a node is never a kernel declaration. Only a pulled root enters  
       anything, and entering keeps the promises it reaches. `promises_kept` checks those promises, not every  
       promise typing named. An unreached promise is no declaration and vouches for nothing.  
     - Goes: `waiting` / `s.waiting`, `typed.done`'s wait (a promise needs no typed callee), `called_term`'s walk,  
       `binder_term`'s place search, and a family value's `value_term` → `term_of` walk under the parameters  
       (`case_index`, `kernel_result`), which reads the value's TERM. Core about +30 and kernel about +15 for C; the −400 needs D (variables)  
       too.  
8. **S8 One answer to "a proposition?"**  
   - What: `in_prop` / `is_prop` read the kernel's `is_proposition` of the TYPE fact; erasure reads that too.  
   - Bool and proposition are one by reflection (wiki/proposition.md:7, :60; SSReflect, Lean's Decidable):  
     - A condition is one bool function, S1's hoisted `T·holds`. As a proposition it is `c == yes`, proved by  
       computing c.  
     - One `bool` (HOL's, with computability tracked): a proposition is an expression of type bool, a predicate a function to bool. Whether it  
       computes is an effect, **Noncomputable** (S8a); an `if` or a `while` refuses it like any effect its context  
       does not allow. A ∀ over nat is a Noncomputable bool.  
     - The double reading goes: type_notation.wap:654-657 (`BOOL_TERM` for a statement where a signature is read)  
       and calls.wap:77-104.  
     - Classical by default: every bool is yes or no, so excluded middle holds for all of them. It stays a named  
       axiom, shown in "rests on"; a definition resting on it is Noncomputable.  
     - Data from a proof only where it cannot tell two proofs apart (subsingleton elimination, accessibility, a  
       decision procedure carrying its proof; `assert(c)` is one). The rules: wiki/decidability.md.  
     - Lean export: a computable bool is a `Prop` with `Decidable` (or `b = true`), a Noncomputable one a plain  
       `Prop`, classical `open Classical`, the effect `noncomputable`. Classical Lean is a model of the one bool.  
     - Alternatives, should the plan change:  
       - `Prop` and `Bool` as two types linked by `Decidable` (Lean): the same rules, two names for users.  
       - Constructive only (no classical axiom): sound and computable everywhere, unbounded statements need  
         constructive proofs. The smallest change: drop the axiom, keep the data-from-proof rules.  
       - Proofs as data (no erasure, no proof irrelevance, Agda without Prop): any proof may decide data, but proofs  
         run and cost at run time, and the classical axiom blocks computation.  
   - Core: about −40 with the double reading. Kernel: 0. Tied to S1: its function returns bool, its proposition is  
     that it returns yes.  
   - Risk: low after S7.  
   - **S8a Noncomputable as an effect** (starts now, needs no other step): effects.wap gains Noncomputable, found  
     like Div: a function using a classical axiom (excluded middle, choice), or calling or given a function that is.  
     `! Noncomputable` beside a result type claims it (Lean's word, alias `! Classical`); `! Pure` refuses it. A  
     proof may use it; a run, folding, an `if` or a `while` refuses it, naming the axiom. wiki/effect.md lists it,  
     wiki/decidability.md and wiki/proposition.md say classical is the default.  
   - **S8b `use constructive`** (later, after S8): refuses a proof resting on a classical axiom; the report already  
     names them.  

9. **S9 Certificates on the pull point** (notes/proof-cache-plan.md §5; notes/theory.md "Proof certificates"; the  
   parked measurements are at tag parked/proof-cache-measure 0c7401b3c)  
   - What: long proofs reuse proofs already certified, above all in code that did not change. Where the kernel judges  
     on demand, it first looks up a certificate by the question's stable key; if there is none, it checks and writes  
     one.  
   - In place: the term writer (extensions/term_bytes.wap), the stable key (lasting names in declaration_asked), the  
     dependency set D (Checker.named, kernel/compute.wap and typing.wap), signed certificates (certify.sh,  
     wap/certificates/allowed_signers, types.certs carried by refresh-seed and compile.sh), kept proofs  
     (certified_or), and the hook: `e.vouched` in the kernel's `declared`, the one entry S2 pulls through.  
   - Left:  
     - builds and the census never read the certificates: the build wiring measured +0.4% (self) to +3.3% (hello),  
       its own certificates included, and is parked on branch build-certs; `wap verify` keeps them;  
     - §5 step 3's gate, kept proofs only where warm is faster than none: `wap verify` over the 171 programs, none /  
       cold / warm (**t4e-port**: certificates.wap, kernel D, term_bytes, certify.sh).  
   - Risk: medium. A certificate applies only where every dependency in D still hashes the same, so changed code is  
     checked again.  
   - **Builds prove nothing** (wiki/proof.md, cli.md, effect.md): a build types and compiles; theorems, laws, loop  
     endings, `! Pure` claims on loops and proof obligations are checked only by `wap verify`, which runs apart from  
     the build and never stops it. Every prover leaves the build path: loops.wap, the linear prover, laws tried,  
     statement_proved. Loop endings alone measured core about −160 and self about −13% (R2 step 1: laws pulled for  
     loop endings are most of what is left). Tests that expect a build to refuse a proof move to `wap verify`  
     lines. Certificates then serve `wap verify` only. **t4e-port** leads, right now; the gate measurement waits.  

The adapted walk (letters.wap:278-311) and the remaining `conversion()` arms (Boxed, Wrapped, Held, Checked,  
Settled) are about `any`, unions and boxing. They stay typing's, outside the kernel by the scope above.  

## 3. Lanes  

Parallel lanes touch different files or different regions of a file, and each names its region.  

| lane | steps | files (regions) | owner |  
|---|---|---|---|  
| A | S2 pulled, then S9's hook and §5 steps 3-5 | types.wap:283-288; terms.wap:54-112; effects.wap:475; calls.wap:50; prove/laws.wap:383-385; prove/linear.wap:288; kernel (D, +6) | **t4e-port**: one lane, because the pull point and the certificate lookup are one entry |  
| G | S9 §5 steps 1-2: term writer and stable key | extensions/term_bytes.wap; certificates.wap `declaration_asked` | **done** |  
| B | S1, then S3 | rules/typed.wap; dispatch.wap:341-346; conditions.wap; effects.wap:533; terms.wap:1038-1114; type_notation.wap:240-457 (subtypes); fits.wap:225-300 (Subtyped/Narrowed arms) | **int-split** for S1, **wap-worker** for S3 after S1 lands |  
| C | S4 curried | type_notation.wap:39-40, :500-581; terms.wap:293-313; calls.wap function_parts reads | **worker-4** |  
| D | S5 letters and values | letters.wap:203-247; type_notation.wap:413, :619-621, :823-835; terms.wap:244-268 | **fable-match** (S5's family half waits for lane C at terms.wap:293-313; the letters half runs now) |  
| E | S6 records | types.wap:251; inductives.wap; kernel/environment.wap:204-289 | **done** |  
| N | S8a Noncomputable effect, then S8b | effects.wap; prove (rests on); wiki effects, decidability, proposition | **done**; S8b's excluded-middle refusal waits on lane D (`not A` over a Prop parameter) |  
| F | S7, S8 | calls.wap / types.wap `typed_form` (writing TERM); terms.wap:415-1033 | **fable-match** leads after S3-S5; then each form is its own card across the fleet |  

Order constraints:  
- A, C, G, N (S8a) and the letters half of D start now.  
- Certificates: S9's lookup goes into lane A after S2 lands, and needs G's writer and key.  
- B: S1 starts now, S3 after S1.  
- E starts now.  
- F starts when S3, S4 and S5 have landed.  

## 4. The check that the program is typed once  

A probe and two outcome lines, none a line count:  

- **Probe P1, each node typed once** (data/one-elaborator/, then a test once it holds):  
  - `scripts/typed-once.sh [program …]` builds a copy of the tree whose `typed_form` and `term_of` name each node  
    they visit (`term_of` only where no TERM fact answers), verifies the programs (default: four laws over nat), and  
    prints the sites typed, the sites `term_of` walks, those typed twice, and the visits per site typed twice.  
  - On its default laws every site `term_of` walks was typed already: 125 of 393 sites, 3.22 visits each.  
  - Done when `term_of` visits nothing: each node's term is the fact typing wrote, so the ratio is 1.  
- **Outcome line T1, pulled:** a script with pure functions and no law, obligation or claim. `wap --stage-costs`  
  (wap-memory's stage costs) shows 0 kernel instructions, and the census line for it shows 0 instances entered.  
  Adding one law about `f` enters `f` and its callees only.  
- **Outcome line T2, one answer:** the audit's wrong-value probes (2026-11-29.md R1) as lines.  
  - `first(xs: list<nat>) as nat := xs#1` given a `list<int>` is refused with the `as list<nat>` fix-it.  
  - `Equal.refl(list<int>, [6, 2, 4])` proves `Equal(list<int>, map([3, 1, 2], x => x * 2), [6, 2, 4])`.  
  - A law over a subtype's value uses its condition without verify's hypotheses.  

  Each gives one verdict, because typing and the kernel read one term.  

## 5. What would need a hook (to the user, not in the plan)  

- **H1, the change rule's aliases:** no hook. subtype.md counts a stored list and one handed to a function value as  
  changed, so all four cases are refusals at compile time without flow analysis: the step before S3.  
- **H2, a statement as both a bool and a truth:** decided, unified by reflection; it is S8, no hook. HOL's  
  Prop = bool is not taken: it is classical and gives bools that cannot run.  
- **H3, the any/union/dispatch boundary.**  
  - A function whose signature holds `any` or a union enters the kernel as an assumption over opaque words.  
  - No hook as long as nothing asks the kernel to look inside it.  
  - A law over such a function stays Tested or Untested. Wanting it Proved would need the kernel to type dispatch:  
    excluded, to the user only if a test asks for it.  

No other step needs a special case in core or kernel: S1-S8 each delete a second encoding and add none. The  
plan's one kernel growth is S9's D (kernel +6), which this plan names.  
