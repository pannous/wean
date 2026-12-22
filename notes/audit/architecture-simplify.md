# wap architecture: where it can get smaller, faster, more general  

Read-only audit of main at e78d6b248. Nothing was built or measured: every line and speed figure below is an  
estimate from reading, to be measured on the branch that tries it. Sizes are `wc -l`.  

## 1. Verdict  

The front (reader, operator table, one rule engine in three stages, sixteen forms) is small and general and should be  
left alone. The weight is in the middle: `core/analyze` is 8,072 lines against the plan's target of 4,898  
(notes/coc-plan.md 5.3), because typing is done twice. The script typer (types, calls, letters, fits, conditions,  
matching, dispatch) works on types whose words are opaque axioms; then a second pass (terms, inductives, recursion,  
courses, loops, laws, holes, unify: about 2,350 lines) denotes the typed code again as kernel terms, with bridge  
functions in both directions. The five files the plan said the elaborator would replace (983 lines then) are 1,483  
lines now, beside the elaborator. Everything in the "seen recently" list is a symptom of that seam: a subtype's  
condition lives as a Node on one side and a declaration on the other, and the second pass runs eagerly over every  
function of every compile, provers linked in. Two cheap moves pay now (a condition is one named function; the second  
pass is pulled by what asks for it); the large one is finishing the merge the plan already describes, one unifier and  
one type world.  

## 2. The simplifications, ranked by leverage  

### 1. A subtype's condition is one named function, made once where the type is declared  

Now: `T where c` keeps `c` as a Node in `TYPES.conditions` (core/type_notation.wap:283-296), keyed by its written  
text. That Node is lowered, wrapped in a lambda and bound again at every reader:  
- the run check, a closure built and called per check: core/analyze/shapes.wap:165-166 through  
  core/rules/typed.wap:56-62 (`written_bound`, `lambda_body`);  
- flow narrowing, re-bound for every subtype at every tested condition: core/analyze/conditions.wap:111-118;  
- typing it as a function value at the end of typing: core/analyze/terms.wap:835-850 (`conditions_typed`);  
- entering it into the kernel under a second name, `<word> holds`: terms.wap:853-868, :944;  
- the effects check of it: core/analyze/effects.wap:403-411; the law matcher: core/analyze/laws.wap:42.  

Becomes: the lower stage hoists every `T where c` to `Define(<T>·holds, [deps…, it: T], c)` beside the type and the  
word names that function's key (`TYPES.conditions: map<int, text>`). It is then typed, entered and effect-checked as  
any function; a check is `Call(name, deps + [value])`, a direct call. `written_bound`, `lambda_body`,  
`conditions_typed`, `condition_entered`, `conditions_computing`, the `DEPENDS` re-read and the `TESTED` rebinding go.  

- Lines: about −120 core (typed.wap −12, terms.wap −45, conditions.wap −10, effects.wap −15, shapes/laws/dispatch  
  −20, type_notation −15), +25 in lowering.  
- Risk: low-medium. A condition written inline in a parameter's type that reads earlier parameters  
  (`(n, it) => it < n`, typed.wap:58-61) needs the hoisted function to take them, which `DEPENDS_AT` already lists.  
  Generic conditions (terms.wap:839 skips them) become an ordinary generic function.  
- Unblocks: the shapes.wap:8 DEBT is paid as its own "Fix" line says; one call per check instead of closure + call;  
  item 3 (obligations name a function, not a Node).  

### 2. Elaboration and effects are pulled, not pushed  

Now: every compile ends typing with four eager passes over all typed functions (core/analyze/types.wap:274-277):  
`instances_entered` denotes every pure function as a kernel definition and has the kernel check it  
(terms.wap:49-58, :77-112), `obligations_entered`, `effects_written` (effects.wap:63-72), `conditions_computing`.  
`effects_written` asks `loop_ends` for every `while` (effects.wap:204, analyze/loops.wap:40-56), which calls the  
linear prover the build links for this alone (compiler.wap:46, :79; prove/measures.wap) and declares int's  
whole law set on first use (prove/integer_laws.wap:17-34): the measured 2%. The only readers of the  
`EFFECTS` fact are a written module's export claims (extensions/wasm/modules.wap:272) and the verify door  
(prove/laws.wap:131).  

Becomes: the entry is already recursive by key (`callee_entered`, terms.wap:114), so drop the loop at terms.wap:55  
and let the roots pull: an obligation, a law or `by`, a type reading a value, `effects of`, a `! claim`, and the  
exports of a module being written (which pull their own effects and carried declarations). `effects_joined` joins  
only the groups reachable from what was asked. This is the `elaborate` stage CLAUDE.md's pipeline names, made a  
function the pipeline calls with its roots instead of a tail of `typed_among`.  

- Lines: about −10, +15. Speed: the 2% at least where no root needs a loop's ending; the denotation and kernel check  
  of every pure function is unmeasured and likely several times that on the self-compile. Measure first.  
- Risk: low. What changes is when, not what. One trap: `s.typed_all` (types.wap:272, terms.wap:93-97) assumes one  
  final sweep; it stays as "typing is done", the sweep is what goes.  
- Unblocks: item 8; a compile of a script that states nothing pays nothing for the theory, which is the plan's own  
  promise ("a script stays a script", coc-plan.md 3.1).  

### 3. One way a proved condition reaches a build  

Now four channels say "this obligation is proved":  
- in process, the kernel: closed ones computed, others by provers when `TYPES.proving` (terms.wap:883-906);  
- across processes, text lines: `check.wasm` writes proved lines, the compiler reads `--proved <file>` and matches  
  them by line text (prove/check.wap:32; compiler.wap:63-65, :143-144; dispatch.wap:37-42  
  `obligations`, `proved_lines`, `proved_met`, three module-level lists);  
- syntactically: a module's law, kept as source Nodes in `build.laws`, is operated, lowered and compiled to a rule  
  pattern again for every candidate call and matched against the re-bound condition (core/analyze/laws.wap:22-56);  
- carried kernel declarations of a compiled module (`TYPES.carried`, modules.wap:94, terms.wap:114-115).  

Becomes: the carried declarations are the one channel. A module's proved law is a carried theorem; an obligation's  
statement (already a term, terms.wap:895) is closed by `unified` against it (core/analyze/unify.wap, which the  
build already links). `check` writes its proofs as carried declarations of the module instead of lines.  

- Lines: laws.wap −65, the lines protocol about −30 (compiler.wap, dispatch.wap, check.wap), `Build.laws` and  
  `laws_proved` (modules.wap:107) −20; +30 for the theorem lookup. Net about −85, and core loses a file.  
- Risk: medium. The syntactic matcher takes "a literal or a path" only (laws.wap:50-53); unification takes more, so  
  some run checks vanish that stay today. That is the wanted direction but changes outputs; needs item 1 first.  
- Unblocks: no text-keyed protocol between two compiles (a line number change silently keeps a check, or the  
  "obligation this compile does not meet" raise, compiler.wap:144).  

### 4. One unifier, one type world (the plan's own unfinished step)  

Now:  
- Two unifiers. core/analyze/letters.wap:206-233 `unified(wanted, given, bound, s)` walks word types threading  
  `list<Answer>`, with conversions folded in (optional wrap, `read_type`, subtype parent, function values); beside  
  it core/analyze/unify.wap `unified(el, a, b)` on the same `Term`s with the same holes (`s.el`). TypingState holds  
  five tables for "not known yet": `unknowns`, `letter_holes`, `letters_in`, `letters_given`, `deferred`  
  (class TypingState, types.wap), all of them holes of `s.el` underneath (letters.wap:14-16).  
- Two readings of one type. Typing's `list<int>` is the axiom `list` applied to `int`; "as the kernel reads it" is  
  made by `kernel_type` (type_notation.wap:311), `kernel_headed` (terms.wap:230-249), `kernel_domain`,  
  `kernel_settled`, `kernel_value`, `kernel_header`, `any_items` (about 70 uses together), and back again by  
  `typing_words` / `opened_letters` (fits.wap:137-140). A function type is `and A (and B none) -> C` for typing and  
  a curried Π for the kernel (terms.wap:246).  
- Words are axioms first and "filled" later: enums become blocks "at the end of typing", or earlier when one of  
  four call sites asks (inductives.wap:34; fits.wap:134, terms.wap:52, :197), through `Fill` and  
  `declared_together` in the trusted kernel (kernel/environment.wap:204-289).  

Becomes, in three landable steps:  
1. Records enter the environment as blocks when declared (`records_added`, types.wap:251), so a word is never an  
   axiom that changes its meaning; `Fill` leaves the kernel and the four `enums_entered` calls become none.  
2. letters.wap's walk becomes fits.wap's conversion (decide the conversion, then call unify.wap's `unified` on  
   what is left); `Answer` lists, `settled_by`, `answered`, `bound_as` go, and the five tables become the  
   elaboration's answers.  
3. The headed/typing_words bridges go once 1 and 2 hold: a type is read once.  

- Lines: step 1 about −60 (kernel −40); step 2 about −200; step 3 about −150. Larger wins follow only if matching  
  and dispatch are then rebuilt on the kernel's cases, which the plan lists and this audit does not estimate.  
- Risk: high, in typing's hottest path; step 2 can slow overload choice (notes/OLD/speed.md "Overloads"). Each step is  
  separately measurable and step 1 is safe alone.  
- Unblocks: "types depend on values" without the GUESS branches (terms.wap has 5), and the debts.md foundation rows  
  that want a function value or list item to have one type.  

### 5. The emitter reads types instead of finding them again  

Now: core/emit/emitter.wap:22 and :295 (both DEBT): `Code` carries a layout the emitter infers bottom-up, an `if`  
joins its arms' layouts, and `signed_fit` answers "does it fit" a second time on wasm layouts beside  
core/analyze/fits.wap. core/emit/equality.wap picks by layout (the native text-match bug in notes/OLD/debts.md).  

Becomes: `layout_of(value_type(n))` at each form; typing writes every conversion as a `Prim`; the emitter refuses a  
form without a `TYPE`.  

- Lines: about −150 to −250 of emit's 2,060, core +20 where typing writes the conversions it still leaves implicit.  
- Risk: medium; every missing fact shows as a refusal at once, so it is findable. Best after item 4 step 1.  
- Unblocks: debts.md's rows on list layouts and function values, which all meet this second typing first.  

### 6. One packed form of a compiled unit  

Now a file reaches a compile five ways: source; the warm state (extensions/warm.wap, operated code plus `<lowered>`,  
`<standard>`, `<numbers>`, `<placed>` entries, :17-27); a module's wap section (modules.wap, "packed as the warm  
state packs the compiler's own", :1-5); the held `types.wasm` (compiler.wap:55, wasm/library.wap); `include`.  
`Operated` caches four phases per file (language.wap:47) and `Language.lowered` a fifth (:46). The warm state and a  
wap section are the same thing written by two writers (`file_entry`, warm.wap:44-46).  

Becomes: the warm state is the wap section of the held library module: one writer, one bringer  
(`build.bringers[".wasm"]`), `LIBRARY` and `WARM_STATE` one embedded file. The native build's own files stay the  
second entry they are (`<placed>`).  

- Lines: about −100 to −150 across warm.wap, modules.wap, library.wap, compiler.wap:81-88.  
- Risk: medium; this is the bootstrap path (seed rule), so it lands right after a seed refresh, alone.  
- Unblocks: debts.md "owned elsewhere" rows on modules (pipeline.wap:252, types/types.wap:3).  

### 7. One compile value; hooks in one place  

Now: `Language` is passed everywhere on purpose ("no stage reads a table another stage fills behind it",  
language.wap:1-4), but typing has `TYPES` (23 fields, type_notation.wap:158), and module-level mutable state sits  
in dispatch.wap:37-42, calls.wap:179 (`typed_readings`), errors.wap:27, :41, paths.wap:20, operator_table.wap:186-189.  
Extension points are three ad hoc injections: `TYPES.prove`, `RULE_WORDS.shown` (compiler.wap:79-80),  
`build.bringers`. terms.wap:856 already works around a second typing in one process finding state held.  

Becomes: `TypeTerms` shrinks to what is a table (terms, places, environment, names); `prove`, `proving`, `refused`,  
`rests`, `carried` and `shown` move to `Build` beside `bringers`; the counters (`assumed`, `defined`, `effects`,  
`enums`, `found`) are computed by the census from the environment instead of kept by every compile. The typed rules  
become a function field of the state: types.wap:26's DEBT says a field's function cannot be called, yet  
terms.wap:558 and errors.wap:30 call one as `(field ?? return ø)(…)`. If that holds, seven analyze files drop  
`use core.rules.typed` and analyze no longer depends on rules.  

- Lines: about −40; mostly a layering gain. Risk: low. Unblocks: two programs typed in one process (census, tests,  
  an editor) without leaks.  

### 8. No prover in the build  

Now the compiler links linear.wap, goals.wap, rewriting.wap, introduction.wap and prove/integers/* (about 1,900  
lines) to answer one quiet question, a counting loop's measure (measures.wap:11-18).  

Becomes one of, in order of preference:  
1. after item 2, the question is asked only where a root needs a loop's ending; int's laws are carried, checked,  
   in the held library (item 6), so no compile proves them again; or  
2. a build answers Div for every `while` and only `wap verify`/`check` proves endings. Sound (Div over-states), but  
   a `! Pure` claim over a loop is then judged by the check door only: a language decision, core cost −160  
   (loops.wap) and a smaller compiler module.  

- Risk: option 1 low, option 2 goes to the user. Unblocks: compiler size and start-up.  

## 3. Duplicate-mechanism audit  

This is the tracking table for this audit. **Done on main** requires a landed implementation and evidence; branch work stays **in progress**. **Shared already** and **intentional distinction** mean no new abstraction is required. **Unverified** is not a finding of duplication. Update the row when evidence, a branch result or a landing changes its verdict. A wrapper, fewer names or a moved file alone does not resolve a row.  

| Remaining audit item | Current verdict | Evidence / next check | Owner |  
|---|---|---|---|  
| a subtype's condition | **shared already** | The typing audit finds one cached `condition_function`, shared by runtime checks and kernel `holds_filled`. `written_bound` lowers syntax; `conditions_typed` instantiates the function. Their existence alone is not a second predicate authority. | wap-audit-typing |  
| discharge an obligation | **consolidation done; intentional import trust; provenance check open** | `one-discharge-channel` landed in `862f5967c`. Certificates deliberately avoid proof rechecking under the benevolent trust model. Theorem markers become axioms through `typed_cache`; kernel declaration entry records axiom dependencies. No false acceptance demonstrated. Check ordinary imported theorem/axiom provenance and disclose the trust assumption; omitted rechecking alone is not a defect. | wap-audit-packing |  
| a packed unit | **shared already; distinct containers retained** | `warm.wap` and `wasm/modules.wap` both use `file_entry` and `file_brought`. Warm-only standard/lowered/placed state differs from a library's stubs and checked declarations; simplify-plan B9 agrees. | wap-audit-packing |  
| the types module's source | **intentional distinction; no consolidation justified** | Held `types.wasm` supplies GC runtime exports; native compilation uses operated source with `NATIVE_MEMORY.files` placements. Both use the shared file codec. Packing branch `680d9e19e`, `notes/audit/packed-state.md`, traces these consumers; merging embedded artifacts alone would not eliminate the distinct inputs. | wap-audit-packing |  
| compile-wide state | **under inspection** | Distinguish shared mutable authority from scoped state; inspect `Language`, `TYPES` and module globals. The separate typing-mode probe made no source changes. | wap-audit-typing |  
| inject an extension | **reset cleanup in progress; broader scope under inspection** | `TYPES.prove` and `TermMaker.proves` have different roles (written `by` versus open obligations). `codex/term-maker-reset` checks replacing nine repeated reset defaults with `TermMaker()` while preserving cross-module callback lifetimes. No hook unification claimed. | wap-audit-typing |  
| a not-yet-known type | **shared hole store; redundant fields removed on main** | `letter_holes` and `unknown_type` allocate in `s.el`; membership and deferred scheduling have distinct roles. `4636e5fbb` removes `Deferred.definition` / `types`, already in `given.function` / `arguments`. Exact-source hello 9/9 and types+letters 93/93 passed. This focused cleanup does not establish that all remaining type-state policies should merge. | wap-audit-typing |  
| show a term | **shared traversal cleanup landed; syntax policies intentionally distinct** | `type_text` delegates through `kernel_text` to `shown`, and `universe_text` to `sort_shown`. `48cb32d41` reuses kernel `head` / `arguments` for Lean applications; exact-source hello + Lean export 15/15 passed. Diagnostic and Lean naming/precedence policies intentionally differ; no common syntax renderer is required. | wap-audit-presentation |  
| kernel naming / boundary | **open; rewrite parked on dependency cycle** | `HOST_FUNCTIONS` derives from `PRIMITIVES`; `WORD_LAYOUTS`, `PLAIN_VALUES` and `BOXED_WORDS` depend on opcode types. Moving only encoding into `opcodes` while retaining `EqualRow` in `primitives` creates a cycle. Moving all runtime vocabulary merely relocates the mixed responsibilities. No new schema or module justified for this slice; representation redesign requires a separate concrete benefit. | wap-audit-presentation |  

The table below identifies the broader mechanisms to inspect; its paths and line numbers are search leads, not proof that each pair remains duplicated.  

| one job | two ways | paths |  
|---|---|---|  
| unify types | Answer-list walk / holes | analyze/letters.wap:206; analyze/unify.wap |  
| a type's meaning | typing's words / "as the kernel reads it" | type_notation.wap:311; terms.wap:230, :823-829; fits.wap:137 |  
| does it fit | typing's conversion / emitter's layouts | analyze/fits.wap; emit/emitter.wap:295 |  
| a value's type | TYPE fact / inferred while emitting | analyze/types.wap:361; emit/emitter.wap:22 |  
| a subtype's condition | Node lambda per use / kernel declaration | type_notation.wap:292; terms.wap:854 |  
| discharge an obligation | kernel, proved lines, law pattern, carried | terms.wap:883; compiler.wap:62; analyze/laws.wap:36; modules.wap:94 |  
| a packed unit | warm state / wap section | extensions/warm.wap; extensions/wasm/modules.wap |  
| the types module's source | types.wasm held / operated in warm state | compiler.wap:52-55, :86 |  
| compile-wide state | `Language` parameter / `TYPES` and module globals | language.wap:46; type_notation.wap:159; dispatch.wap:37 |  
| inject an extension | `build.bringers` / `TYPES.prove` / `RULE_WORDS.shown` | language.wap:43; compiler.wap:79-80 |  
| a not-yet-known type | unknowns, letter holes, deferred calls, boxed any | types.wap TypingState; letters.wap:18, :57 |  
| show a term | `type_text` / kernel `show` / lean export | type_notation.wap:422; kernel/show.wap; prove/lean.wap |  
| "kernel" | the emitter's forms and opcodes / the trusted theory | kernel/forms.wap, opcodes.wap, primitives.wap; the rest |  

The last row is a naming matter with a cost: the trusted base reads as 3,634 lines but about 350 of them (forms,  
surface, opcodes, primitives) are the emitter's input and wasm's codes, not theory.  

## 4. What to leave alone  

- **The reader, operator table and rule engine** (core/parse 1,760, core/rules 1,459, sugar 464). One matcher, one  
  template builder, three stages that differ only in what a hole may ask. This is the part that makes spellings  
  cheap; its debts (hygiene, DERIVED) are local.  
- **The sixteen forms and one walker** (kernel/forms.wap, core/stage.wap). Facts on nodes cost 7% (`fact_of`),  
  but notes/OLD/speed.md already measured that keying them otherwise does not pay; the lever there is name tables.  
- **The kernel's rules** (terms, levels, compute, equal, typing, inductive, recursors, nested, quotients: about  
  1,900 lines). `equal.wap` and `unify.wap` walk alike, but merging them would put untrusted answering inside the  
  trusted comparison. Keep the copy; it is what "only the kernel is trusted" costs.  
- **The kernel's numbers** (numbers, counting, magnitude: 830 lines). Large, but notes/kernel-length.md has the  
  shrink list and the exact-int decision rests on it.  
- **Dispatch on `any` and one instance per argument tuple** (dispatch.wap, calls.wap). They are what makes an  
  untyped script run; the plan replaces them (sums distribute over cases) only after item 4, not before.  
- **The native driver and C glue** (extensions/native, 2,300 lines): outside the compiler, loaded by no compile.  
- **The type table by place** (type_notation.wap:313-325): interning so a fact can name a type by a number is the  
  right shape while facts are Nodes.  

## Met on the way (not architecture)  

- notes/backbone.md is retired to notes/OLD, yet 27 files (AGENTS.md, wap/, notes/) cite it as the stage  
  contract.  
- notes/coc-plan.md 5.3's size table is far from the tree (analyze 8,072 against a target of 4,898; compiler about  
  22,300 against the 17,000 ballpark); notes/kernel-length.md counts integer_laws.wap at 360 lines, now 35 plus  
  prove/integers/.  
- notes/OLD/extension-hooks.md documents warp's twenty-hook table; wap has `build.bringers` only.  
- kernel/forms.wap:6 carries a `(user 2026-11-17: …)` tag, against the comments rule.  
- core/analyze/types.wap:26's DEBT premise looks stale (item 7).  
