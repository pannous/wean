# S7 finish: from typing plus a fallback walk to one elaborator

Read on main 52f80c671. Line numbers are that tree's. "§0" is notes/audit/one-elaborator.md §0: its rule, its checks
1-10 and its steps 1-9. "L1-L3" are lessons 1-3 of notes/design/compare-elaborators.md:
- **L1:** the elaborator's output is the kernel term, so the bridges are deleted, not kept.
- **L2:** a node postpones at most once, as a pending local carrying its Γ, with one resume that may not postpone.
- **L3:** one rule per form, laid out so a writer outside the rules shows in a diff.

Core costs are net lines, estimated from reading. The supervisor's decisions on the open questions are in §7; where
they differ from the text above them, §7 rules.

## The shape today

- `term_of` (core/analyze/terms.wap:456) reads a TERM fact. Where there is none, or `held_term` (:532-539) turns the
  fact down, it runs `form_term` (:458-469), which rebuilds the term from the node's form.
- The fallbacks in `argument_term` (:488-492) add two more forms: `Fn` (`lambda_term`) and a function's name
  (`function_named`).
- Typing writes TERM in five places today:
  - `with_term_of` (core/analyze/types.wap:430): literals only;
  - `with_term_read` (:437), through `with_parts_term` (:452), `with_call_term` (:455), `with_case_term` (:462) and
    `with_closed_term` (:997);
  - `with_binder_made` (:749): the let and loop names;
  - `prim_typed` (:1009): Empty;
  - `type_value` (:491).
- Each of these writers reaches its result by calling `form_term` under a reading that `reading_typing` (:444) and
  `known_under` (terms.wap:1311) build again **for every node**. Typing therefore already computes R_form, but by the
  walk, and it rebuilds Γ per node. This breaks checks 4 and 5.
- **The meter has a blind spot.** `walked` counts only nodes with no fact (:456). Two cases rebuild without being
  counted:
  - a node whose fact `held_term` turns down: a local not bound in the reading, or a callee not entered
    (`callees_entered`, :542);
  - every `form_term` call that typing's writers make themselves.
  So 34804 is a lower bound.
- **wap already postpones in three ways (against L2):**
  - `waiting`/`s.waiting` (terms.wap:548, :76-101, :266-273): a read gives ø, and a later read walks again;
  - the retype loop in `shaped_typed` (calls.wap:1074-1078): a whole body is typed again where an own call came
    before the result was known;
  - unknowns settled at the program's end (`settled_everywhere`, types.wap:330): nothing re-terms afterwards.
- **The bridges (L1)** are used 79 times in 7 files:

  | bridge | uses |
  |---|---|
  | `kernel_type` | 18 |
  | `value_headed` | 20 |
  | `kernel_headed` | 13 |
  | `kernel_value` | 13 |
  | `entered_type` | 9 |
  | `kernel_settled` | 6 |

  The files are type_notation, terms, statements, recursion, loops, inductives, types, calls and fits.
- Of §0's delete list, `built_termed` and `own_calls_read` are already gone from main.

## 1. Form table: one row per branch of the walk, grouped by mechanism

Six mechanisms cover every row. No row needs a fix of its own at a single site.

- **M1, a retype keeps its term.** Whatever writes TYPE (`with_type_of`, types.wap:428) calls `termed`. Today
  `with_term_of` deletes the term instead.
- **M2, every node leaves typing with TERM, Pending or Empty.** `termed` wraps `typed_form` (:380). The top level is
  a frame whose Γ is its globals (`global_local`, terms.wap:305).
- **M3, Γ as frame state.** A binder's local is made once where its scope opens. Readers never enter a local.
- **M4, recursion compiled term to term.** An own call is an application of the instance's promised constant, which
  `definition_of` swaps for the recursor's hypothesis.
- **M5, proof nodes promised.** A node whose term the provers give holds a promised proof constant at its statement,
  and verify fills it at pull.
- **M6, postpone once (L2).** A rule that lacks a fact it needs writes Pending: a fresh local of the node's type, kept
  in Γ's pending list with the Γ it was made in. Its parents build on that local. One resume runs at the function's
  close and replaces the local by the rule's result, or by Empty. A resumed rule may not postpone again; asking to
  is an error, never a walk.

**R_form type (L1).** In every row the rule returns the term at the typing type, so no reader asks
`value_headed`/`kernel_value` for a type. Wherever the bridges are still needed, the row says so.

| # | form (walk branch) | where typing should write it | what goes missing today | §0 step | mechanism |
|---|---|---|---|---|---|
| A1 | Call, `called_term` | types.wap:385 → `termed` | erased by conversion retypes (`result_converted` calls.wap:1131, `converted` fits.wap:329-364, `at_tails` :315) and by settling (letters.wap:142-149); calls built after typing through `word_called` (calls.wap:507) get only `with_type_of`; at top level `with_term_read` returns n (types.wap:438) | 3, 4 | M1+M2 |
| A2 | Call, `binder_called` | same | as A1, and a lambda parameter has no local | 2, 3 | M3 |
| A3 | Symbol: parameter or local | types.wap:872 | `as_found`'s wrappers (types.wap:888-903) erase it; the `entering_locals` early return (:439); globals at top level get none | 2, 3, 4 | M1+M3 |
| A4 | Symbol: a pattern's name, a lambda parameter, a `while` variable | at the bind: `pattern_typed` (matching.wap), `function_value_typed` (function_values.wap:27), loops | no local made when bound; `minor_of` (terms.wap:1037), `lambda_term` (:501) and `variables_reading` (loops.wap:63) enter fresh ones | 2 | M3 |
| A5 | Symbol: a function's name, `function_named` | types.wap:856 | erased by `function_converted` (function_values.wap:148, the known leak) and `member_settled` (:156) | 3, 4 | M1 |
| A6 | Symbol: a case with no fields | `case_typed_as` types.wap:990 | none where the enum has letters, or parameters with unknowns (inductives.wap:304, :322) | 3 | M2; M6 where the unknowns settle later |
| A7 | Call of a case with letters, `found_applied` | inductives.wap:296 | built only at read time, through holes | 3 | M2 |
| A8 | List literal | data.wap:89 | ø while the item type holds unknowns (terms.wap:578); nothing re-terms once they settle | 3 | M6 (pending until the settle), M1 |
| A9 | Record literal (Key) | data.wap:30 | as A8 | 3 | M6, M1 |
| A10 | Get, `field_term` | calls.wap:445 | only `field_read`'s arm writes it | 3 | M2 |
| A11 | Prim | `prim_typed` types.wap:1005-1009 | prims built after typing (`boxed` fits.wap:426, `checked_cast`, `boxed_tested` conditions.wap:224) get neither TERM nor Empty | 4 | M1+M2 |
| A12 | Text, a type as a value | `type_value` types.wap:489 | none where the type has letters; `written_type_value` (:486) erases it | 3 | M1; letters need S5 |
| A13 | Case as an if, `choice_term` | types.wap:394 | `known_arm`'s Block (conditions.wap:37-40); `tested_reads`' If; tails converted by `at_tails`; premises rebuilt by `known_under` | 2, 3, 4 | M1+M3 |
| A14 | Case as a match | types.wap:393 | met: `minor_of` takes the local typing made for a pattern name 676 times over the self-compile, a fresh one once (effects.wap:367 `Number(value)`, its typing type not the field's); typing makes no arm premise. The premise "the subject is this case" is a capability for proofs, not a walk: it comes back on demand, not as S7 work | 2, 3 | M1+M3 |
| A15 | Block | types.wap:517 | its R_form reads its statements again (statements.wap:64-90) instead of folding `let_in` over its children's TERMs; Blocks that conversions build carry none | 3, 4 | M2+M1 |
| A16 | Fn (fallback) | function close: the lambda's Define, then its Fn node | never written; read again at every use with fresh locals and an `effects_joined` gate (terms.wap:498) | 1, 5 | M3 + close |
| A17 | Call `recursive_called`/`items_called`; Case `guard_read` | an own call as a promise; compiled in `definition_of` | readable only under a `Recursion` that rereads the body (recursion.wap:68-353) | 6 | M4 |
| A18 | Call of the own instance, or of a mutual callee, before it is done | `callee_constant` (terms.wap:520) | `waiting` (:548) defers it, and the read walks later | 6 | M4 where the result is written; M6 where it is not (pending until close) |
| A19 | Call `by_term`/`chain_term`; Symbol `refl_term`; `proof_known` | `termed` | typing proves nothing (`proof_by` returns ø when `x.typing`, :833) | 7 | M5 |
| A19b | Call `settled_term` (statements.wap:105, `obligation_entered`) | `termed` | a plain build decides closed obligations by computation, so it stays a plain R_form arm, never a promise | 3 | M2 |
| A20 | Call `kernel_called` | types.wap:385 | its proposition holes need `proof_by` (:646-651) | 3, 7 | M2+M5 |
| A21 | Proposition-valued calls in a type's place | `statement_term` calls.wap:101-108, `statement_at` :411-416, `value_term` terms.wap:266-273, `index_read` inductives.wap:160-167 | each types the node again in a bare frame, then walks it | 2, 3 | M3 |

| A22 | Call read to ø: out-of-fragment tests (`not`, `==`, `!= ø`, `#`, `present` on Optional, text, lists) | `termed` | R_form gives ø and nothing is written, so every read walks again; about 10.9k of the self-compile's 32.2k walks (the walk map) | 3 | M2: ø is written as Empty |
| A23 | Literals: ø, Number, True/False with no `form_term` arm; Try | `termed` | 162 fileless ø, 94 literals, 7 Try | 3 | M2 |
| A24 | If, Case, Block read to ø because a part reads to ø (`holes#i.pattern == ø` as a condition) | `termed` | 3506 walks; A22 writes Empty for the Call only, so the If around it reads again | 3 | M2: a form with an Empty part is Empty |
| A25 | A term held under a local the reading frame does not bind (rejected, "unbound local") | the Γ API: a read enters the frame the term was written in | 12010 rejections, 430 of them lambda parameters; §0.8 covers only the 153 "callee not entered" | 2 | M3 |
| A26 | Get that `field_term` reads to ø: 904 on a record the kernel holds as no inductive (Reader, TypeTerms, Range …), 830 on an inductive that is no structure (TypingState, Term, Matcher), 149 on a receiver read to ø (A22, A24), none on a missing field | every class declared as a one-constructor inductive: a function-typed field is a Pi field under the positivity check (no `writes_function` gate, inductives.wap:83), a parent is the first field `to_parent` whose projection is the conversion (Range < list<int>), defaults are construction sugar; `field_term` projects through the one-case eliminator, so a type in a mutual or nested block (Term, TypingState, Matcher) projects like a lone one | 1883 | 3 | M2: projection; Empty only for what stays ø |
| A27 | (a) a block refused by strict positivity because a type of it sat inside `map`: TypingState, Joining, Entering through `body_gammas: map<text, Entering>`; (b) Language and Build are refused: the field Language -> text -> bool is a negative occurrence | (a) `map` as a kernel block `map(K, V) { entries(keys: list(K), values: list(V)) }` (wap-worker); (b) none, the refusal is right | 137 TypingState field reads | – | M2 |

**The walk map (miner, on c0b3e63a9 after arm-statements, cold as `vitals.py --walked`: walked 24, rejected 15236,
formed by typing 150610, 9124 functions typed whole; data/s7-walk-map/runs/c0b3e63a9/map.md). Done is walked = rejected
= 0:**

| walks | form and place | owner |
|---|---|---|
| 20 | the compiler's top-level script, wap/compiler.wap:61-150: `==` 9, Symbol 6, `in` 2, `>` 2, `<` 1 | worker-5 (globals) |
| 2 | Fn: format.wap:26 `at => kept_given(…)`, statements.wap:137 | worker-4 |
| 2 | Call `!`: emit/functions.wap:138, analyze/declarations.wap:82 | wap-99 (Calls) |

| rejected | reason and form | owner |
|---|---|---|
| 14982 | unbound local: Call 9382 (`==` 1406, `present` 1098, `not` 1070), Symbol 4363, If 409, List 252, Case 223, Block 185, Get 143, Prim 24, Try 1 | int-split (A25) |
| 254 | callee not entered: Call 211, If 26, Case 8, Block 6, List 3 | t4e-port (§0.8) |

Rejected by file: scope.wap 1283, rules/patterns.wap 796, types/lists.wap 745, calls.wap 684, type_notation.wap 643,
stage.wap 642, types/maps.wap 636; top sites maps.wap:55 (153 + 102), scope.wap:306 (110 + 110), patterns.wap:139 (85,
84, 84), lists.wap:214-216 (72-73 each), kernel/terms.wap:47 `enum Level` show 68.

**Groups:**

| mechanism | rows |
|---|---|
| M1 | A1, A3, A5, A8, A9, A11, A12, A13, A15 |
| M2 | A6, A7, A10, A11, A15, A20, A22, A23, A24, A26 |
| M3 | A2, A3, A4, A13, A14, A16, A21, A25 |
| M4 | A17, A18 |
| M5 | A19, A20 |
| M6 | A6, A8, A9, A18 |

**Where L2 does not fit wap as stated:**
- **Unknowns that settle late.** They settle through other functions' calls, after this function's close
  (`settled_everywhere` at the program's end). Here the one resume is the settle, not the close; the "once" rule
  stays.
- **Proof nodes.** Lean fills its synthetic metavariables at the end of a declaration. wap builds prove nothing, so
  M5's promise is filled at verify's pull; that is not a postponement inside typing.
- **The retype loop in `shaped_typed`.** It is typing inferring a result *type*. It stays typing's for now and is not
  replaced by a pending node (see Q10).

## 2. Erasers and the one rule for each

| # | eraser | what it does to TERM | rule |
|---|---|---|---|
| E1 | `with_type_of` → `with_term_of`, types.wap:428-433 (74 callers in 10 files) | deletes it from every node that is not a literal | the TYPE writer calls `termed`; an unchanged type keeps the TERM |
| E2 | `refitted`/`with_facts_of`, stage.wap:90-102 | copies the original's TERM onto rebuilt parts (`at_tails`, `settling` dispatch.wap:362, `returns_converted`, `rebuilt`), leaving a stale term | TERM is derived: `with_facts_of` never copies it, and `termed` re-derives it |
| E3 | `facts_settled`/`member_settled`, letters.wap:142-149 | sets TYPE directly | settling is a retype (E1) and the single resume of M6's pending nodes |
| E4 | `function_converted`, function_values.wap:134-151 | retypes in place | E1; an Adapted conversion's term is the adapter applied to the child's TERM |
| E5 | `converted`/`repacked`/`at_tails`/`empty_as`/`boxed`/`checked_cast`/`tested_reads`/`unboxed` (fits.wap:329-430, types.wap:900-903) | new nodes with no term | E1 + E2 |
| E6 | `known_arm` (conditions.wap:37-40), `arm_as` (matching.wap:65) | rebuilt and retyped | E1 + E2 |
| E7 | `with_term_read`'s catch-all, types.wap:441 | turns a refusal into "no term", so the node is walked later | R_form gives a term, Pending (once) or Empty; a refusal stays a refusal |
| E8 | the retype loop (calls.wap:1074) with `with_binder_made` (types.wap:754) | `binder_locals` grow on every retype, so later TERMs name stale locals | Γ is frame state, started fresh in each `body_typed` |
| E9 | readers that type again (`statement_term`, `value_term`, `index_read`, `statement_at`, `subset_found` conditions.wap:126) | type in a bare frame, without the place's Γ | a value in a type's place is typed in the Γ of that place |
| E10 | `settled_value`/`instances_placed`, types.wap:630-642 | swaps a call for its settled node | the settled node is typed and carries its own TERM; the settling call is M5 |
| E11 | `waiting`/`s.waiting` (terms.wap:548, :76-101, :266-273) | postpones without a placeholder, any number of times | M6: one pending local with its Γ, one resume |

Not erasers: `placed_like`, `uncalled_left`, `distinct_instances`. `kind_rewritten` and `readings_typed` run inside
`typed_form`, so the M2 wrap covers them.

## 3. Anti-workaround guards (on top of §0's checks)

A reviewer refuses a branch that:
1. writes TERM anywhere except `termed` and the function close. That includes `with_fact`/`with_name_fact(…, TERM, …)`
   at a call site. By L3 this shows in a diff: the TERM constant is named only in the rules file (§4 K3).
2. adds a per-form or per-word case to `term_of`, `held_term` or `termed`.
3. copies TERM between nodes by hand instead of letting `termed` re-derive it.
4. keeps a bridge "for now": a `with_*_term`, `reading_typing`, `known_under`, `binder_entered` or `x.typing` still
   called after its step; **or adds a caller of `kernel_type`, `kernel_headed`, `value_headed`, `entered_type`,
   `kernel_settled` or `kernel_value` (L1).** Their counts only go down, measured at each landing.
5. enters a local inside an R_form arm or a reader for a name typing bound.
6. lowers `walked` by turning `held_term` down more often or by catching more refusals: walked and rejected both go
   down.
7. adds a flag that says whether a read happens "while typing".
8. computes purity or effects inside `termed` (check 6).
9. lands a mechanism next to the old one without deleting the old one.
10. edits a test or a reds line to go green, or calls `form_term` from outside `termed`.
11. **(L2) postpones twice:**
    - a resumed rule writes Pending again;
    - a pending node is resumed anywhere but its one resume point (the function close, or the settle for late
      unknowns);
    - the resume reads the function again instead of the pending list.
12. **(L2) stores a Pending node without its Γ, or rebuilds Γ at resume.**

## 4. Cleanup after walked = 0, in landing order

Each step lands and is tested on its own: `test/wap/run.sh --wait` on the areas it touches, plus verify verdicts on
the laws, proof, subtype and int pages, plus the self-compile `--stage-costs`.

| # | step | goes | core change |
|---|---|---|---|
| K0 | (before step 1) the meter counts rejected reads and typing's own `form_term` calls; it also prints the bridges' call counts, the L1 meter | stage.wap:26,50, terms.wap:456 | +3 |
| K1 | `term_of` becomes a fact read | the `form_term` fallback, the walked counter, `argument_term`'s fallbacks (:488-492) | −10 |
| K2 | `held_term` becomes `fact_type(fact_of(n, TERM))` | its bound check, `callees_entered` (:532-546), `headed_read`/`typed_read` at reads | −15 |
| K3 | **(L3) one rules file.** `termed` and the R_form arms move into one file, the only one naming TERM, behind one signature `termed(n, Γ)`. The typing-time writers fold in: `with_term_of`, `with_term_read`, `reading_typing`, `with_parts_term`, `terms_held`, `with_call_term`, `with_case_term`, `with_closed_term`, `with_term` (types.wap:428-465, :997-1002) | as listed | about −40 +15 |
| K4 | **(L2)** Pending and its one resume replace `waiting`/`s.waiting`, `entered_only`/`s.holds_only`, `typed.done`'s wait and `Entering.typing` (:412 and its readers :498, :522, :538, :676, :833, :1195, :1328, types.wap:448) | as listed | about −40 +12 |
| K5 | binder re-entry goes | `binder_entered`, `local_entered`, the search in `binder_local`/`binder_place`, `binder_locals/binders`, `known_under`; `Obligation.known` becomes a Γ snapshot. A (known_under, Obligation.known → Γ, variables_reading, −26) done with E+F; B (binder re-entry) rides with §0.9 | about −35 |
| K6 | lambdas | none: a Fn's lambda term fits only where a call checks it against a function parameter (`argument_term`); elsewhere the value is a closure of type fn<…>, so `lambda_term` stays the call-argument rule and `lambda_read` stays for recursion.wap | 0 |
| K7 | blocks | the term half of `block_term`/`body_term`/`valued` becomes R_Block; the Flow prover half stays verify's | about −40 |
| K8 | recursion | rereads under a `Recursion` become transforms of TERM(body) (recursion.wap, 353 lines) | about −60 |
| K9 | `definition_of`/`instance_entered` | `definition_of` becomes the close's fact plus the recursion compile plus the result fit; `instance_entered` loses its wait and re-entry branches | about −35 |
| K10 | readers that type again read facts (A21, E9) | as listed | about −20 |
| K11a | **(L1) the bridges inside the rules go:** `value_headed` and `kernel_value` (33 uses), because each rule returns its term at the typing type | as listed | about −35 |
| K11b | **(L1) the signature bridges go:** `kernel_headed`, `entered_type`, `kernel_settled`, `kernel_type` (46 uses in type_notation, terms, loops, fits, inductives). Deleted, not kept: each one leaves with the S-step that makes typing's type the kernel's (S3: the subtype strip; S4: curried Π, `kernel_headed`'s reshaping; S5: letters and family values) | as listed | about −80, landed with S3-S5 |

The sum is about −300 core net before K11b and about −380 after it, close to §2 S7's −400 +120.

**Where L1 does not fit wap as stated.** wap keeps typing types outside the kernel's fragment: `any`, unions,
dispatch and effects. So "term and type together" holds only inside the fragment, and the TYPE fact stays as the
type of record for the rest. The bridges die because, inside the fragment, typing's types become kernel terms
(S3-S5). They do not die because TYPE leaves. Until S4 lands, K11b cannot land; guard 4 freezes the bridges'
callers meanwhile.

**Where L3 does not fit wap as stated.** Idris keeps one file per form. wap's forms are about 15 arms of one match,
and a new file needs a `uses:`/`spec:` line (scripts/compiler-growth.sh). The wap form of the lesson is one rules
file with one signature, and TERM named only there. A grep for `TERM` outside that file is the review check: it
could become a line in compiler-growth.sh, which counts rule arms per form.

**Architectural simplifications this opens:**
- **`held_term` collapses to `fact_of(n, TERM)`.** Yes. The only readers are R_form, in the same Γ, and the close,
  which abstracts over Γ. Provers read closed definitions, or a Γ prefix they hold.
- **Entering shrinks to Γ.** It becomes `TypeFrame.gamma` plus the pending list. Entering and TypeFrame merge;
  `by_key` and `s` stay only with the prover readers.
- **The pull point becomes trivial.** `instance_entered` only declares the close's term, so S2 and S9's hook sit on
  one small function.
- **terms.wap splits** into the rules file (typing's) and the kernel's signature and entering code, about 1400 lines
  down to about 900.
- **Type and term from one pass.** That holds after K3, because the TYPE writer is the TERM writer. TYPE derived from
  TERM waits for S3-S5 and covers the fragment only (Q6).

## 5. Work split

Each owner holds the regions named, and no region has two owners at once.

| step | owner | regions | needs |
|---|---|---|---|
| K0 meter (walked, rejected, bridge counts) and a walk map by form and reason (data/s7-walk-map) | **miner** | terms.wap:456, stage.wap:26,50 | none |
| §0.1 cost (`lambda_term`'s gate, `called_term`'s key) | **worker-5** | terms.wap:493-529, :666-681 | none |
| §0.2 Γ API: parameters, lets, `for`, premises | **int-split** | types.wap:190-240, :500-533, :740-764; calls.wap:1085-1145; conditions.wap:25-55 | none (in review) |
| Γ pushers: pattern names | **wap-memory** | matching.wap | Γ API |
| Γ pushers: lambda parameters, top-level globals | **worker-5** | function_values.wap:20-60; terms.wap:300-312 | Γ API |
| §0.3 `termed` in the rules file (K3 layout, L3) | **int-split** | types.wap:374-475, :990-1009; terms.wap:454-469 | Γ API |
| §0.4 conversions and erasers E2-E6, settle-time resume (E3) | **worker-4** | fits.wap:300-470; function_values.wap:120-165; letters.wap:130-150; stage.wap:90-102 | `termed` |
| §0.4 builders: data and reads | **wap-worker** | data.wap; calls.wap:430-510; flow.wap:137; conditions.wap:224 | `termed` |
| §0.5 function close: Define and Fn TERM, plus the Pending list and its one resume (M6) | **worker-5** | calls.wap:1135-1145 (after int-split leaves it); function_values.wap:27-35 | builders |
| §0.6 recursion (A17/A18), K8 | **wap-memory** | recursion.wap; terms.wap:386-400 | close |
| match R_form from pattern locals (A14) | **wap-memory** | terms.wap:894-1074 | its pushers |
| constants and Prop-valued calls (A7, A20 constants, A21), K10 | **fable-match** | inductives.wap:150-357; calls.wap:79-110, :400-420; terms.wap:226-300, :624-661 | `termed` |
| §0.7 proof nodes (A19, A20's holes) | **t4e-port** | terms.wap:562-573, :824-872; statements.wap:93-100 | fable-match's kernel_called change landed |
| §0.8 `held_term` without `callees_entered`, K9 | **t4e-port** | terms.wap:530-561, :65-125 | proof nodes, recursion |
| §0.9 delete the walk (K1-K3 finish), K4, K5, K7's term half | **worker-5** | rules file; terms.wap:403-447, :1311-1342; statements.wap:55-109 | all above; miner confirms walked = rejected = 0, and the walkless rehearsal (wip-s7-walkless) passes theory_verify, theory_elaborate, theory_values and theory_statements at the listed reds |
| A24/A15 Block, If, Case read to ø (Block 181, If 65, Case 9) | **worker-5** | the rules file's Block/If/Case arms | the close |
| K7's Flow half | **t4e-port** | statements.wap, the rest | K1 |
| K11a | **worker-4** | rules file arms (after int-split hands it over), recursion.wap, statements.wap | K7, K8 |
| K11b | **worker-4** (S4, lane C), **wap-worker** (S3), **fable-match** (S5, lane D) | type_notation.wap; terms.wap:154-350 | each with its S-step |

## 5b. What the walkless rehearsal found

The self-compile meter counts the compiler's own source; law types, enum indices and refusals sit in readers that source barely uses. The rehearsal (term_of reads only held terms) on c991cf9f8 found 52 regressions:

| reason | count | owner |
|---|---|---|
| a function's definition does not compute: block, loop, join and match read their parts under their own reading (K7's term half, K5, the loop/join regiven, the valued rebase) | 25 | **worker-5**, **int-split** |
| a law's or family's type cannot read its values: the written type is typed under one reading and read under another | 15 | **fable-match** |
| a refusal raised inside a reader vanishes: typing raises it where it writes the term (a proof is judged unfitted by the kernel; a `by` proof is proved where it resumes) | 7 | **worker-4** |
| an enum index in a declaration has no term: declarations are typed in no frame (a declaration Γ, as for globals) | 4 | **wap-worker** |
| `by` and axiom proofs, `type of f`: follow from the rows above | 8 | none |

Guards that wait for a mechanism, each marking its node Empty with a reason the meter counts:

| guard | removed by | owner |
|---|---|---|
| the close writes no term when a type holds a family's level parameter (`quotient(T, R)` before R settles) | a local entered at a family whose letters are not settled waits and is read at the close, as an unsettled node does | **fable-match** |

### walkless D (wap-worker)

The rehearsal (term_of reads only held terms) beside main, on the same 16 theory areas, turns 21 lines red that main
passes. Ten are B's (#255, nat narrowing: the four theory_statements choice and let lines, theory_verify:125-126; #255b, a
narrowing call's term: theory_subtypes:45 a place past a list's end, theory_effects_wanted:18 a while over nat locals,
theory_elaborate:105 an optional value holding a value of its type, theory_verify_wanted:26 a case whose field is a
value), one is C's (theory_elaborate "recursion on a list's rest's rest"). D is the other 10:

| line | what stays without a term |
|---|---|
| theory_subtypes:74, :79, :80, :81, :82 | an arm entering a subtype: its condition's proof (refused by unproved condition) |
| theory_subtypes:70, theory_elaborate:178 | a function whose parameter's condition reads the parameter before it: its call stays opaque |
| theory_subtypes:67 | a subtype of a subtype passed where the middle one is wanted: Proved, but rests on text |
| theory_subtypes_wanted:29, :34 | a function value over a subtype; a narrowed value a return gives |

### The walk deletion: lines red without the walk that main passes

The deletion (wip-s7-walk-delete, worker-5) beside its base, both run as the whole suite in the cloud and again on main 063403638, turns 18 lines red that its base
passes, and none the other way; each has an owner:

| lines | what stays without a term | owner |
|---|---|---|
| theory_statements: a let computes, a choice without an else, a choice's parts join, choices in a row; theory_verify:125 a match on a nat whose arms each give a nat; theory_subtypes:45 a place past a list's end; theory_effects_wanted:18 a while over nat locals; theory_elaborate:105 an optional value holding a value of its type; theory_verify_wanted:26 a case whose field is a value | a narrowing call's value (`projection(·Subset, 1, f(0))`) holds no term | **t4e-port** (#255b) |
| theory_subtypes:74 | an arm entering a subtype: its condition's proof, covered by #273 with core-trusted | **t4e-port** |
| theory_subtypes:79, :80, :81, :82 | an arm entering a subtype: its condition's proof (s7-arm-narrowed) | **wap-worker** |
| theory_subtypes:70, theory_elaborate:178 | a parameter's condition reading the one before | **t4e-port** |
| theory_subtypes:67 | a subtype of a subtype where the middle one is wanted | **wap-worker** |
| theory_subtypes_wanted:34 | a narrowed value a return gives | **t4e-port** |

## 6. Open questions

1. Where `termed` is called: hooked into `with_type_of` (74 builder sites, no per-site calls), or a wrap at
   `typed_form` plus a call at each builder.
2. TERM as a derived fact: should `with_facts_of` (stage.wap, semi-frozen) stop copying it?
3. The meter first (K0), with check 8 judged on walked plus rejected?
4. The shape of a proof node's term: `promise(…, called: yes)` keyed by the node's place?
5. Out-of-fragment nodes: plain Empty?
6. TYPE derived from TERM: in S7 or after S3-S5?
7. The top level as a frame whose Γ is its globals?
8. Cost (check 9): skip the re-term when the type is unchanged?
9. The E8 stale-binder bug: inside §0.2?
10. (L2) The retype loop in `shaped_typed` versus a pending result resumed at close.
11. (L2) Two resume points: the function close, and the settle for late unknowns.
12. (L3) One rules file, or one file per form.

## 7. Decisions (supervisor, S7 architect)

1. **Hook `termed` into the TYPE writer.** §0 check 1 reads: the writers are `termed`, reached through the TYPE
   writer, and the function close.
2. **TERM is derived.** `with_facts_of` stops copying it. It lands with worker-4's eraser step, as a fix that makes
   the core do what §0 says.
3. **K0 lands next, but blocks nothing in review.** Γ is judged on today's meter. Every branch after K0 reports
   walked and rejected, both before and after, against its own base.
4. **Promise keyed by place and instance**, `proof·<instance_key>·<place_key>`, as already agreed for §0.7.
5. **Out of the fragment:** a plain Empty per node. The function keeps the kernel's refusal (`unopened`), and the
   meter counts unopened functions, so the gap stays visible without a fact on every node.
6. **TYPE from TERM stays out of S7**, after S3-S5, fragment only.
7. **Yes, the top level is a frame** whose Γ is its globals.
8. **Yes, skip the re-term when the type is unchanged**, measured on `termed`'s branch before the builders land.
9. **Done inside §0.2:** Γ is opened once per typed function.
10. **Keep the retype loop in S7.** The pending result is its own step after S7, because it changes which programs
    type.
11. **Two resume points accepted**, each once.
12. **One rules file.** compiler-growth.sh refuses `TERM` named outside it.
- **Pending (M6) does not enter Γ's review.** Γ lands as it is; the pending list arrives with the function close
  (§0.5, worker-5), and K4 removes `waiting` then.

## 8. After the elaborator: what `all … are`, is-properties and finite types lack

Probed on main e5b8c747b with main's compiler (programs in data/otw7/after/, run.sh there). No compiler code
exists yet for `are`, `that are`, `all X:`, `is <operator>`, `is a`, `∀ T:` or a type's value count.

### `all … are`, `that are`, `all X:`
- Wiki: all.md:14-21 (`are` is the plural of `is`: `all X are P` is `for x: X { it is P }`, `xs that are P`
  keeps the items `it is P` holds for; computes over a list or finite type, a statement to prove over an
  unbounded one); iteration.md:40-58 (`print nums that are even`, `all [1,2,3]: print it`, `all numbers > 2:`);
  decidability.md:24-26 and effect.md:50-53 (a bool over every value of an infinite type is Noncomputable).
- Reds: test_iteration_wanted.wap :16 `all [2, 4] are even`, :17 `all [1, 2, 3] are > 1`, :18
  `[1, 2, 3, 4] that are even`, :9 `nums that are even`, :5-7 `all [1,2,3]: walked.add(it)`, :12-13
  `all numbers > 2: above.add(it)` (reds.txt 216-221, 1148-1150); neighbour: test_keyword_wanted.wap:93
  `added(all [1, 2], 10)` (reds.txt 1014, a splice, not `are`).
- Cause (probed): `all [2, 4] are even` and `[1, 2, 3, 4] that are even` → "nothing defines this name": no
  sugar rule reads `are` or `that are`, so `are` is read as a name. `all X:` → "wap does not lower this form".
  The model is sugar/loops.wap:17-30 (`for $items $body` with `it`): `are` as the plural of the `is` rule
  (sugar/types.wap:28) over `for`/`filter`, so it inherits every reading `is` has (item 2's gaps included).
  The Noncomputable mark for a bool over an unbounded type (types/effects.wap:4, analyze/effects.wap:594-616)
  exists, but nothing gives it to `for n: nat` yet.

### is-properties: `x is p`, `x is > 0`, `n is positive`, `x is a T`
- Wiki: equality.md:61-65 (a property is called on the value, `x is even` is `even(x)`; an operator takes the
  value on its left, `x is > 0`; a subtype's test is its condition; `is a`/`is an` ask the type only; a word
  naming both a value and a test is refused with both readings); theory.md:19-25 (a property is a function
  from a value to a proposition; a type is a property of values).
- Reds: test_equality_wanted.wap :27 `3 is > 5`, :28 `7 is positive`, :29 `3 is a number` (reds.txt
  1145-1147); :26 `4 is even` is green.
- Cause (probed):
  - `3 is > 5` → "nothing defines this name": the one rule, `$x is $p: predicate => $p($x)`
    (sugar/types.wap:28, hole resolved in core/rules/matcher.wap:187-203 hole_declaration), takes only a
    declared one-parameter bool function; an operator after `is` matches nothing.
  - `3 is a number` → "(Call a number) is no type": `a number` is read as a call of `a`; no rule takes
    `is a`/`is an`.
  - `7 is positive` → `yes` on main once the program declares `type positive = int where it > 0`: the subtype
    condition works. The red line's file declares no `positive`, so it fails with "positive names no type and
    no test". That is the test's missing declaration (or a library `positive`), not a compiler gap: to the
    interviewer.
  - The refusal of a word naming both a value and a test is not built (code reading).

### Finite types: a statement or law over every value of bool, an enum, a range, a class of finite fields
- Wiki: decidability.md:11-20 (a condition over a finite type computes by walking its values without a list;
  a law over one is proved by running it only when its proof says so, `law one_neutral: ∀ Z5: it * 1 == it :=
  refl`; `wap verify` runs a statement when reasoning fails and the type has few values, `--run-limit`, a
  million by default; a type's value count comes from how it is made: an enum's cases, a range's bounds, a
  class's product of its fields'); all.md:20.
- Reds: test_proof_wanted.wap :66-67 `law zero_added: ∀ nat: it + 0 == it` (a `∀` over a type binding `it`),
  :68-70 `law one_neutral: ∀ Z5: it * 1 == it := refl`, :71 `∀ Z5: it * 1 == it` → yes, :72-74
  `class Pair5 { a: Z5; b: Z5 }` with `law swapped_sum: ∀ Pair5: …` (reds.txt 1137-1144);
  test_proposition_wanted.wap:21 `type of ((n: nat) -> n + n == 2 * n)` → Prop (reds.txt 355).
- Cause (probed):
  - `∀ Z5: it * 1 == it` → "wap does not lower this form": no rule reads `∀ T:` (sugar/laws.wap:4-6 knows
    only `law X: for $binder {$type} …`).
  - `class Pair5 { a: Z5; b: Z5 }` → "a field has a type": a range type alias is not taken as a field type;
    this blocks the class row before finiteness matters.
  - `law one_neutral: for z: Z5 { z * 1 == z }` compiles on main; its verdict is not checked here.
  - Nothing counts a type's values: law_runs (extensions/law_runs.wap:1-9, lib/laws.wap:16-27 trial_values)
    tries samples (bool's `[no, yes]` happens to be complete; enums, ranges and classes get `[]`); proofs split
    an enum by cases (prove/enum_laws.wap:55, kernel/counting.wap:481 for_every) but no run walks every value,
    and there is no `--run-limit`.

### Order (by what each unblocks)
1. `is` readings (operator after `is`, `is a`) — `are` inherits them.
2. `are` / `that are` / `all X:` as the plural of `is` over `for`/`filter`.
3. A range alias as a field type; `∀ T:` binding `it`; a type's value count and the walk of every value,
   behind `--run-limit`.
