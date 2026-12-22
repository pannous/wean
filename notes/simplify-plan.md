# The simplify plan: every unification, cleanup and removal found in wap  

One list of what can be unified, generalized or deleted, for workers to take item by item. Every figure is an  
estimate from reading; the branch that does an item measures it. Lines named are where the code stood when the item  
was written: grep the function name, not the number. Paths are under `wap/` unless they start with `lib/`, `test/`,  
`scripts/` or `notes/`.  

How to read an item:  
- **Now**: the special cases or copies, with their places.  
- **Becomes**: the one mechanism that replaces them.  
- **Net**: estimated net lines by layer (core, kernel, types, sugar, extensions, lib, scripts); negative is saved.  
- **Needs**: what must land first. **Tests**: the areas to run (`bash test/wap/run.sh --wait <area>…`).  
- **Size**: small (under an hour, one worker, the standing OK where it is a shrink) or big (its own branch and lane).  
- **OTW n**: step n of the one-type-world roadmap already covers it; take it there, not here.  
- **owner** (the tables' last column): the session that builds the item. An empty cell is open: a worker whose list  
  is done takes the next open item by rank and writes its name there.  

Rules that hold for every item: a kernel or core change beyond a pure shrink goes to the interviewer first; a name  
used in two files is renamed with `wap rename` and the fleet told; no item brings an old shape back.  

## Index, by net lines saved per risk  

Small items first (low risk, do now), then big ones. Within each block the best ratio is on top.  

| id | what | net | risk | size | owner |  
|---|---|---|---|---|---|  
| S46 | kernel twins: one name for one fold | −6 kernel | low | small |  |  
| S11 | hex and base parsing once | −5 | low | small |  |  
| S12 | one escape table, read both ways | −3 | low | small |  |  
| S14 | one definer / several candidates, one helper | +2 | low | dropped | |  
| S50 | helpers only the provers use leave the kernel | −9 kernel | low | small |  |  
| S53 | types words written again in lib | −5 | low | small |  |  
| S15 | Scope copied by one helper | 0 | low | small |  |  
| S20 | rule-engine small copies | −2 | low | small |  |  
| S22 | brackets and separators spelled once | −15 | med | small |  |  
| S25 | one address cast word | −4 | low | small | wap-t4e-port, partly done on module-format-once: the native duplicates only |  
| S26 | prover twins over Building and Sums | −17 | med | small | wap-int-split |  
| S28 | measured recursion and `for` share the count walk | −20 | med | small, waits for the roadmap's fact-in-scope step |  |  
| S29 | going under a binder once | −6 | med | dropped: 0 net, kernel +2 |  |  
| S48 | one way into a function type's binders | −15 kernel | med | small |  |  
| S56 | one recursor call builder | −8 kernel | med | small |  |  
| S49 | the judgement cache is a Memory | −7 kernel | med | small |  |  
| S55 | Numbers reads the literals' truth | −6 kernel | med | small |  |  
| S54 | WASI calls declared one way | −9 types | med | small |  |  
| S30 | the function being typed, held once | −6 | med | small | wap-int-split |  
| S32 | one trial of typing that leaves nothing behind | −3 | med | small | dropped |  
| S33 | `where script` is an annotation guard | −10 | med | small | wap-worker-5 |  
| S34 | sugar a plain word replaces | −8 sugar | low-med | small | skipped: one rule for `type of`/`effects of`/`axioms of` would match any `word of`; `to`/`..` as functions risk loops and the compiler's own source. trait/reflexivity aliases done on simplify-sugar (−4) |  
| S35 | enum helper rules with twin arms | −5 | med | small | skipped: −1 net at medium risk |  
| S36 | `circumfix` is a row of the declaring table | −4 | low-med | small | wap-worker-5, after a seed refresh: needs Fixity.Circumfix in the types module |  
| S38 | the grammar is a parameter of the read | −5 | low | small | skipped: language.grammar is read engine-wide, so passing it down is not small |  
| S39 | the script's shown value is a fact, not a Prim | −5 | low | small | skipped: the `@shown` annotation is lost on the compiled-module path, and it saves 0 lines |  
| S40 | same name, two meanings: renames | 0 | low | small |  |  
| S41 | comments that tell history, orphans, stale markers | −20 | none | small | wap-worker-4 |  
| S42 | scripts: dead ones, `.warp` names, warp paths | −80 scripts | low | small |  |  
| S43 | test harness: one program runner, one tree path | −45 | low | small |  |  
| S45 | notes: counts and dead names | −70 notes | low | small |  |  
| B1 | lib's `.warp` leftovers | up to −260 lib | low | small, a decision | wap-worker-4 |  
| B3 | elaboration and effects are pulled | +5 (the plan's own −10, +15) | dropped as a shrink: it grows the core; only a measured compile-time win could bring it back |  |  
| B6 | records are blocks when declared (OTW 6) | −60 | med | big |  |  
| B7 | the GC list runtime in plain wap | ≈−5 to −10 | dropped: the raw helpers are 25 lines (lists.wap add, pop, slice, item get and set), their wap twin is as long; equality.wap's record, enum and list walks are per type, which plain wap could write only with a deriving mechanism it lacks |  |  
| B8 | the emitter reads types | −150 to −250 | med | big, not audited |  |  
| B9 | one packed form of a compiled unit | ≈−15 extensions | dropped: the two writers already share file_entry and file_brought; the warm state's own entries (standard words, lowered modules, placed files) stay, only ≈15 lines of glue would go |  |  
| B10 | typing in one pass | −90 to −120 | high | big |  |  
| B11 | a persistent environment instead of take-backs | −86 | dropped: ids are log places never given twice, so a take-back marks, never drops; layering keeps taken_back and adds layered access to six maps (≈0 net, slower); the holes' trail has the same shape |  |  
| B12 | one compile value; hooks in one place | −40 | dropped: ≈0 net, the fields are read where no Language or Build is held (typing, errors' 12 callers) |  |  
| B14 | law and proof handling leaves the rule stage | 0 (core −35, extensions +35) | dropped: a move, no shrink, and it needs B12's hook, dropped |  |  
| B15 | conversions are declared functions | −5 (core −25, types +20) | dropped: under −10 by the plan's own figure, and it needs the subset structure |  |  
| B16 | one lookup for primitives | −20 | dropped: ≈−3, each `if` becomes one row; the builders are emitter functions the kernel cannot name |  |  
| B17 | int's operators declared once | −30 | med | big, waits for exact-int-run (after one-type-world) |  |  
| B18 | facts are looked up by number | 0, speed | low | big, not audited |  |  
| B19 | identity by number from bind on | −60 to −90 | high | big |  |  
| B20 | one runner for tests | ≈−8 scripts | dropped: compile.sh ran, test_self.sh self_built_ran and test_native.sh native_ran are 3 lines each, one runner with a compiler or native option saves ≈8; the in-process `wap test` is a feature, no shrink |  |  
| B26 | one rebuild of a term's parts in the kernel | measured: kernel ≈−14 | high | big, interviewer: placed_all, bound_from, with_levels lose their 5 rebuild arms each, rebuilt +9; contained and replaced enter a hypothesis per binder, a second shape (≈−8 with its own helper); a closure per part in the hottest walk |  |  
| B27 | the kernel names no library word | −45 kernel | high | big, interviewer |  |  
| B28 | the built-in types are enums of the types module | large | high | big, interviewer |  |  
| B22 | sum normal forms once | −40 | high | big, not audited |  |  
| B23 | core names no library word | 0 to −30 | high | big, not audited |  |  
| B24 | raw words and `use` read from declarations | −15 | med | big, not audited |  |  
| B25 | step notes of finished theory work | up to −280 notes | low | small, a decision |  |  

## Small items  

### S11. Hex and base parsing once  
- **Now**: core/parse/atoms.wap `digits_value`, lib/text.wap `hex_value`, lib/math.wap `from_base`.  
- **Becomes**: `from_base(t, base)` in types/numbers.wap; lib calls it now, the reader after a seed refresh.  
- **Net**: lib −3, core −2, types +0. **Tests**: hex_page, numbers_written. **Size**: small, two landings.  

### S12. One escape table, read both ways  
- **Now**: the reader reads `\e \0 \x.. \u{..}` (core/parse/atoms.wap:15-17, :214-231); `escaped` in  
  types/texts.wap:417 writes back only `\\ \" \n \t \r`.  
- **Becomes**: one letter-to-character table in texts.wap that both read.  
- **Net**: −3. **Tests**: string_page, interpolation, reader. **Size**: small. See "Bugs to probe" 6.  

### S14. One definer or several candidates, one helper  
- **Dropped**: built, the sites differ more than they share and the helper nets core +2.  
- **Now**: "one definer gives `DEFINED_AT`, several give `CANDIDATES`" built by hand at core/analyze/types.wap:643-644,  
  modules.wap:59-60, scope.wap:538, dispatch.wap:285, function_values.wap:77, :178, :191, calls.wap:409.  
- **Becomes**: `function_named(word, at, definers)`.  
- **Net**: core −5. **Tests**: modules, overloading, functions_calls. **Size**: small.  

### S15. Scope copied by one helper  
- **Now**: `Scope` rebuilt field by field in core/analyze/names.wap:26 `within`, scope.wap:366 `declaring`, :437  
  `lettered`, and :350 `looped_scope`, which passes four of the five fields.  
- **Becomes**: one copy-with on `Scope` the four use.  
- **Net**: 0. **Tests**: letters, loops. **Size**: small.  

### S20. Rule-engine small copies  
- `True()`, `False()`, `Empty()` spelled beside types/nodes.wap in rules/templates.wap:164-170.  
- **Net**: core −2. **Tests**: rules, reader, operators. **Size**: small.  

### S22. Brackets and separators spelled once  
- **Now**: nodes.wap:132-153 `opening`, `closing`, `separator_text` as three matches; `OPENERS`/`CLOSERS` in  
  core/parse/lexemes.wap:32-33 and again in extensions/usage/fix.wap:37-38; `SEPARATOR_ORDER`, `SEPARATOR_CHARS`,  
  `SEPARATORS_WRITTEN`, `BRACKETS` in parse/layout.wap:8-12. The comments at nodes.wap:36, :39 promise  
  `Bracket.Square as text` and `Separator.Comma as text`, which neither enum gives.  
- **Becomes**: `enum Separator` in looseness order with its spellings (`as int` is the looseness, `as text` the  
  spelling); one `BRACKET_PAIRS` text indexed by case.  
- **Net**: types −8, core −5, extensions −2. **Needs**: lands alone after a seed refresh (enum order).  
  **Tests**: reader, nodes, format through operators. **Size**: small.  

### S25. One address cast word  
- **Now**: `prim i32.wrap_i64` declared as a word of its own in types/memory_lists.wap:22, :87, memory_texts.wap:14,  
  numbers.wap:65, prelude.wap:250, extensions/native/c.wap:12 `pointer_at`.  
- **Becomes**: one word the others use. **Net**: types −3, extensions −1. **Tests**: native, memory builds.  
  **Size**: small.  

### S26. Prover twins over Building and Sums  
- **As built**: blocked: linear.wap's zero is `natural(numeral 0)` and lean_int's `natural(·count_zero)`, compared with `same`; choosing one zero is a decision.  
- **Now**: `zero_of`, `complete`, `sound` in prove/integers/lean_int.wap:33-36 and linear.wap:466-470;  
  `count_sums` (integers/counts.wap:47) and `int_sums` (linear.wap:456) build one Monoid; linear.wap:462-478 keeps  
  its own `law`, `law_equated`, `added`, `minus_of`, `summed`, `int_stated`, `truth_computed`.  
- **Becomes**: `Sums` holds a `Building` and uses lean_int's words; one `monoid_of`.  
- **Net**: extensions −17. **Needs**: check first that the two `zero_of` are the same term, not only equal after  
  computing (`normal` and `same_sum` compare by `same`). **Tests**: theory_arithmetic, theory_verify. **Size**: small.  

### S28. Measured recursion and `for` share the count walk  
- **Now**: core/analyze/recursion.wap:176-198 `measured_defined` and statements.wap:178-203 `walked_keeping` build  
  one count-recursor term (motive `k => Π(binders + [premise(k)]), result`, a zero case, a step case, applied to the  
  start and to `AT_MOST_SAME(start)`); only the premise differs. The `AT_MOST_TRANS` chain is written three times  
  (recursion.wap:211, :286; statements.wap:195), the `whole`/`smaller` pair twice (recursion.wap:208-209, :270-271).  
  `at_most_successor` (statements.wap:226-232) rebuilds n ≤ n+1 at every loop.  
- **Becomes**: one count walk taking the premise; n ≤ n+1 a theorem beside `AT_MOST_TRANS` in  
  kernel/counting.wap `measure_laws_declared`. Course-of-values recursion (courses.wap) stays its own scheme: it  
  computes on open values and needs no size functions.  
- **Net**: core −25, kernel +5. **Needs**: the follow-up "a fact in scope with its proof is written one way" of the  
  one-type-world roadmap touches the same lines: do them together. **Tests**: theory_measures, theory_statements,  
  loops, theory_nested. **Size**: small to medium.  

### S29. Going under a binder once  
- **Now**: fresh variable, recurse, abstract back, four times: core/analyze/terms.wap:258 `binder_headed`;  
  holes.wap:148-158 `bound_filled`/`filled_under`; unify.wap:133 `bodies_unified`; kernel/equal.wap:101  
  `bodies_equal`.  
- **Becomes**: `under(c, binder, domain, body, f)` in the kernel. **Net**: core −8, kernel +2.  
  **Needs**: the interviewer (kernel). **Tests**: theory_elaborate, theory. **Size**: small.  

### S30. The function being typed, held once  
- **Now**: `s.within` (core/analyze/types.wap:79; saved and restored at calls.wap:900-916), `f.typed_function`  
  (types.wap:220), `f.function` (types.wap:218; set at calls.wap:884), which only ever means "inside a function".  
- **Becomes**: `f.typed_function` alone; `obliged` (dispatch.wap:338) takes the frame.  
- **Net**: core −6. **Tests**: check, global_write, theory_statements. **Size**: small.  

### S32. One trial of typing that leaves nothing behind  
- **As built**: measured +1: `tried(s, step)` folds `trial_taken` and `trial_undone`, but the Trial class stays and `conforms` sets its key inside the step. Dropped.  
- **Now**: save, try, restore by hand at core/analyze/calls.wap:622-625 `conforms`, :701-703 `does_as`,  
  types.wap:402-403 `law_tried`; `Trial` (calls.wap:709) keeps a part of the state.  
- **Becomes**: `tried(s, step)`, shaped like `settled_if` (letters.wap:32), keeping all of what a step can write.  
- **Net**: core −3. **Tests**: trait_wanted, functions, laws_page. **Size**: small. See "Bugs to probe" 2.  

### S33. `where script` is an annotation guard  
- **Now**: core/rules/stages.wap:33-36, :102-105, :124, :340, :354, the field `Rule.fact` (language.wap:21) and  
  rules/termination.wap:25 serve one rule, sugar/calls.wap:15.  
- **Becomes**: `rule @script (Block …)` through the annotation mechanism the engine has. Engine code for one rule  
  each goes the same way: `comma_headed` (rules/stages.wap:73-78, for sugar/loops.wap:24) and `own_line`  
  (rules/lines.wap:25-30, for extensions/c/foreign.wap:75).  
- **Net**: core −20. **Tests**: rules, hello, loops, native. **Size**: small.  

### S34. Sugar a plain word replaces  
- `trait` (sugar/types.wap:25) is `Alias("trait", "class")` beside `struct` and `record`  
  (types/operators.wap:171, :179). Tests: trait_page.  
- `reflexivity => refl` (sugar/laws.wap:19) is a `word_aliases` row; an alias applies only where nothing defines  
  the name, so prove/goals.wap:55's own `reflexivity()` is untouched.  
- `type of`, `effects of`, `axioms of` (sugar/types.wap:4, :6, :7) are one rule,  
  `$word: Symbol of $x => Symbol("$word_of")($x)`.  
- `to` and `..` between two values (sugar/ranges.wap:4-5) are `to(from: int, last: int): Range` and `..` beside  
  `class Range` (types/prelude.wap:188); the open-ended rules stay. The untyped rule shadows  
  lib/units.wap:137 `to(q: Quantity, target: Quantity)` today. Tests: ranges, units.  
- Waiting on blocks as arguments: `unless` (sugar/conditions.wap:15; wiki/charged.md writes it as a function),  
  `implies` (:32), `??` (:49). `and`/`or` stay rules: the first part narrows the second.  
- To the interviewer, a wider meaning: `→` in a head (sugar/definitions.wap:6) as `Alias("→", "as")`.  
- **Net**: sugar −8, types +4. **Size**: small, one commit per bullet.  

### S35. Enum helper rules with twin arms  
- **Now**: in sugar/records.wap the `($case = $spelling)` and `$case: Symbol` arms have one body at :182-183,  
  :185-186, :193-194, :196-197, :204-205.  
- **Becomes**: one `case_bare` normalizer applied once in the enum rule (:153). **Net**: sugar −5.  
  **Tests**: enum_page, enum. **Size**: small.  

### S36. `circumfix` is a row of the declaring table  
- **Now**: core/parse/operator_table.wap:14, :72, :74, :94 test `CIRCUMFIX_WORD` apart from `declaring_words`  
  (types/operators.wap:145-150); the counts `#words == 6`, `#rest == 5`, `rest[1 .. 4]`, `words[2 .. 5]` (:76,  
  :93) hard-code the length of `precedence_above`.  
- **Becomes**: a `Declaring` row with `Fixity.Circumfix`; lengths read from the list. **Net**: core −4.  
  **Tests**: operator_page, operators. **Size**: small.  

### S38. The grammar is a parameter of the read  
- **Now**: core/pipeline.wap:140-146 `read_in` saves and restores `language.grammar` outside any `try`.  
- **Becomes**: the file's grammar is passed down; nothing to restore. **Net**: core −5.  
  **Tests**: modules, rules, hello. **Size**: small.  

### S39. The script's shown value is a fact, not a Prim  
- **Now**: sugar/calls.wap:15 wraps a script's last value in `Prim(shown, print(show(…)))`;  
  core/emit/emitter.wap:71-76 splits the program by that name; emit/primitives.wap:77 passes `SHOWN_VALUE` and  
  `READ_AS_IS` through.  
- **Becomes**: the rule's template writes a fact; the emitter reads it. **Net**: core −5.  
  **Tests**: hello, show. **Size**: small.  

### S40. Same name, two meanings: renames  
- In analyze: `result_given` (types.wap:199, calls.wap:832); `tested_reads` (types.wap:696, dispatch.wap:274);  
  `unboxed` (fits.wap:315, types.wap:699); `counted` (fits.wap:181, data.wap:34); `field_bound` (scope.wap:141,  
  :348); `part_typed` (calls.wap:325, matching.wap:223); `letters_filled` (fits.wap:96, scope.wap:397);  
  `names_type` (conditions.wap:211, scope.wap:234); `names_constant` (scope.wap:314, types.wap:724: also one fact  
  asked twice); `candidates_of` (calls.wap:493, :542); `within` (names.wap:26, types.wap:717); `named_in`  
  (declarations.wap:133, names.wap:28); `passed_types` (calls.wap:492, :741); `defined_in` (names.wap:30,  
  variables.wap:26).  
- In the front: `placed` (parse/lexemes.wap:91, operator_table.wap:117); `joined` (language.wap:73, :95,  
  parse/operators.wap:97); `declared_below` (stage.wap:451, parse/operators.wap:43); `annotated` (stage.wap:436,  
  parse/cascade.wap:186); `key_text` (nodes.wap:120, format.wap:49); `quoted` (errors.wap:44, parse/atoms.wap:140);  
  `escaped` (parse/atoms.wap:217, types/texts.wap:417); `line_told` (parse/raw.wap:17, pipeline.wap:69); `failed`  
  (parse/lexemes.wap:74, nodes.wap:189).  
- In lib: `value_text` (lib/template.wap:126, lib/toml.wap:154); two classes `Version` (lib/semver.wap,  
  lib/version.wap); `finished()` in lib/frames.wap, lib/host/native.wap, lib/timers.wap.  
- **Becomes**: one of each pair renamed with `wap rename`, the fleet told. **Net**: 0. **Tests**: the suite.  
  **Size**: small each; batch them between landings so no branch rebases over a rename.  

### S41. Comments that tell history, orphans, stale markers  
- Orphans and misplaced: core/pipeline.wap:147, :273; analyze/types.wap:46; compiler.wap:89-92 (cut-off fragments).  
- History words ("no longer", "Later", "today", "yet"): pipeline.wap:55; stage.wap:13-14; errors.wap:7, :9;  
  bindings.wap:71; a `(user …)` tag at kernel/forms.wap:6; card and DONE notes in nodes.wap:22-23, :28, :30-33; a  
  commented-out rule at sugar/definitions.wap:37.  
- Markers whose reason is gone: terms.wap:257 GUESS (a named kernel maker passes as a function value: it does);  
  inductives.wap:49 GUESS (a class is a one-case block: settled); inductives.wap:192 TODO on nested inductives  
  (kernel/nested.wap exists; close when the census shows Node defined).  
- A debt that may be paid: analyze/types.wap:26-27 says a function value read from a field cannot be called, so  
  analyze `use`s core.rules.typed; terms.wap:115 and :599 call one. If it holds for `KindRules`, seven analyze  
  files drop that `use` (part of B12).  
- Messages a user sees that say "yet" or "so far" or name a step: rules/lowering.wap:234, rules/patterns.wap:242,  
  emit/equality.wap:34, emit/values.wap:45-46, analyze/flow.wap:139, types.wap:672, scope.wap:328.  
- **Net**: −20, no code. The user's own comments and TODOs stay word for word. **Size**: small.  

### S42. Scripts: dead ones, `.warp` names, warp paths  
- No caller: scripts/library-page.sh (42 lines), scripts/startup-context.sh (25). Delete, or wire the first into  
  the landing check if the wiki's library page is still made by it.  
- Wap programs named `.warp`: scripts/wap-census.warp (441), scripts/wap-size.warp (55); rename, with the eight  
  references (test/wap/ratchet_census.sh, notes/agents/wap-owner.md, notes/agents/simplifier.md, test/test_lists.wap).  
- warp's store and an environment variable as an interface: scripts/lib/platform.sh:2-5 (`/workspace/warp-store`,  
  `$HOME/.cache/warp/compilers`, `WARP_COMPILER_STORE`); scripts/cloud-toolchain.sh:3, :21, :53, :56, :74 installs  
  into `$ROOT/warp`. Stale comments: scripts/lib/wap-beside.sh:57, refresh-seed.sh:93, coverage.sh:3, job-slot.sh:10;  
  `*.warp` globs in repeated-code.sh and coverage.sh:54-55 once B1 is decided.  
- The seed's path computed twice: scripts/refresh-seed.sh:26 and test/wap/compile.sh:16: one function in  
  scripts/lib/wap-beside.sh.  
- **Net**: scripts −80. **Needs**: the cloud suite reads cloud-toolchain.sh, so that part lands with a cloud run.  
  **Size**: small, the cloud part medium risk.  

### S43. Test harness: one program runner, one tree path  
- **Now**: test/wap/test_drawing.sh:7 `compiled`, :51 `headless` and test_sound.sh:42 `muted` are one helper;  
  test_drawing.sh repeats a four-line "X's words compile" check for seven modules; test_guarded.sh:4-6 and  
  test_job_slot.sh:6 compute the tree's path again; test/native/checks.sh is one file in a folder of its own.  
- **Becomes**: `program_run <name> <text>` beside `ran` in test/wap/compile.sh; a table loop for the seven modules;  
  `tree` set once in checks.sh, which moves into test/wap/.  
- **Net**: test scripts −45. **Tests**: drawing, sound, guarded, job_slot. **Size**: small. B20 is the large form.  

### S45. Notes: counts and dead names  
- notes/agents/lead.md and supervisor.md send the wiki workers to notes/OLD/wiki_pages.md, which is gone: those two  
  lines name its successor.  
- notes/kernel-length.md carries counts far from the tree.  
- **Net**: notes about −70. **Size**: small; each deletion is the note owner's call.  

### S46. Kernel twins: one name for one fold  
- Equal's header and refl terms (equality.wap:23-24) typed again in inductive.wap:248-254 `equality_checked`: one  
  `equal_shape(level, equality)`.  
- `!=(a: text, b: text)` (types/prelude.wap:110) is covered by the generic one at :114.  
- **Net**: kernel −6, types −1. **Needs**: the interviewer's nod (pure shrinks of the kernel).  
  **Tests**: theory, theory_nested, theory_recursors_wanted. **Size**: small.  

### S48. One way into a function type's binders  
- **Now**: kernel/inductive.wap:212-231 `Entered`, `Binders`, `binder_entered`, `binders_entered`, `binder_domain`,  
  `binder_body` (the last two take a checker they never read); kernel/recursors.wap:27-52 `Local`, `Opened`,  
  `opened` for the same job; nested.wap:133 `passed` is `instantiated_all(body_under(t, #given), given)`.  
- **Becomes**: `Local`/`opened` alone, no count meaning every binder. **Net**: kernel −15.  
  **Tests**: theory_recursors_wanted, theory_nested, theory. **Size**: small.  

### S49. The judgement cache is a Memory  
- **Now**: kernel/typing.wap:23-34 (`judged`, `judgements`, `earlier_judgement`) and the Checker fields at  
  environment.wap:388-390 repeat the hash-then-`same` lookup of `Memory` (environment.wap:362-373).  
- **Becomes**: a `Memory` of types. **Net**: kernel −7. **Tests**: theory wide, the verify wall time.  
  **Size**: small.  

### S50. Helpers only the provers use leave the kernel  
- **Now**: kernel/counting.wap `told` (:321), `told_equal` (:332), `ints_equal` (:319), `product_counts` (:305-308)  
  are called from prove/integers/ alone.  
- **Becomes**: they live in prove/integers. **Net**: kernel −9, extensions +9. **Tests**: theory_arithmetic.  
  **Size**: small.  

### S53. types words written again in lib  
- lib/map.wap:26 `copy(m)` has the signature of types/maps.wap:134: the lib one goes.  
- lib/time.wap:66 `padded` copies types/floats.wap:165 and adds negatives: one, in types.  
- One name, another meaning (rename, S40): lib/file.wap:113 `absolute_path` and types/system.wap:142;  
  lib/markdown.wap:218 `escaped`; lib/toml.wap:162 `float_text`; lib/image.wap:134 `zeros`.  
- **Net**: lib −5. **Tests**: maps, time. **Size**: small.  

### S54. WASI calls declared one way  
- **Now**: nine WASI rows in kernel/primitives.wap:33-41; three more through `prim foreign("wasi_snapshot_preview1",  
  …)` in types/host.wap:91-103; the module's name spelled again at primitives.wap:44, extensions/native/run.wap:66,  
  extensions/c/functions.wap:17.  
- **Becomes**: every WASI call through `foreign(WASI, …)` in types, the rows leaving the kernel; or, cheaper, the  
  three as rows. **Net**: types −9 or kernel −9. **Needs**: the interviewer picks. **Tests**: files, effects, native.  
  **Size**: small.  

### S55. Numbers reads the literals' truth  
- **Now**: `Numbers.truth`, `yes_case`, `no_case` (kernel/numbers.wap:28-37) always hold `e.literals`' values; two  
  `truth()` functions (compute.wap:84, numbers.wap:277); a local lambda named `ints_equal` at numbers.wap:214.  
- **Becomes**: one source. **Net**: kernel −6. **Tests**: theory_arithmetic, theory. **Size**: small.  

### S56. One recursor call builder  
- **Now**: four hand-written wrappers: `counted` (kernel/counting.wap:71), `listed` (:118), `int_split` (:323),  
  `truth_split` (logic.wap:37).  
- **Becomes**: `recursed(b, type, level, motive, arms, major)` reading `RecursorFacts` to bind each case's fields.  
- **Net**: kernel −8. **Tests**: theory, theory_arithmetic. **Size**: small.  

## Big items  

- Roadmap: typed literals by fact rules: the reader marks a literal, a sugar rule types it, so core names no types word  
  (TEXT_WORD, PATH_WORD); needs NO_HEAD for a lone typed hole, fact rules exempt from termination, a rule's output  
  dropping the fact.  

### B1. lib's `.warp` leftovers  
- **Now**: three files without a wap twin: lib/repl.warp, lib/wasm.warp, lib/interpret.warp. No wap compile reads them.  
- **Becomes**: each is ported in plain wap, or deleted (git keeps it). A decision per file for the user.  
- **Net**: lib up to −260. **Size**: small, a decision.  

### B3. Elaboration and effects are pulled  
- **Now**: typing ends with eager passes over every typed function (core/analyze/types.wap `instances_entered`,  
  `obligations_entered`, `effects_written`, `conditions_computing`); `effects_written` asks `loop_ends` for every  
  `while`, which calls the linear prover.  
- **Becomes**: the roots pull: an obligation, a law or `by`, a type reading a value, `effects of`, a `!` claim, a  
  written module's exports. The entry is already recursive by key (terms.wap `callee_entered`).  
- **Net**: core −10, +15; the gain is compile time. **Needs**: nothing. **Tests**: effects,  
  theory_effects, modules, check, and the self-compile measure. **Size**: big.  

### B6. Records are blocks when declared (OTW 6)  
- **Now**: a record's word is an axiom filled later through `Fill` and `declared_together`  
  (kernel/environment.wap:204-289), asked for by `enums_entered` (core/analyze/types.wap:441, inductives.wap:34).  
- **Becomes**: `records_added` enters the block at the declaration. **Net**: kernel −40, core −20.  
  **Needs**: r1-one-unifier step 3. **Size**: big.  

### B7. The GC list runtime in plain wap  
- **Now**: `adding_function`, `popping_function`, `list_slicing_function` as raw instructions in  
  core/emit/lists.wap:42-63, and core/emit/equality.wap (97 lines); the memory build has the same runtime in plain  
  wap (types/memory_lists.wap).  
- **Becomes**: wap over the array and struct primitives in types/. **Net**: core −100, types +60.  
  **Needs**: the speed benchmarks before and after. **Tests**: lists, equality, native, self. **Size**: big.  

### B8. The emitter reads types  
- **Now**: core/emit/emitter.wap infers a layout bottom-up (`Code` carries it, an `if` joins its arms', `signed_fit`  
  answers "does it fit" beside analyze/fits.wap); equality picks by layout; two ways to take a value out of an `any`  
  (emit/emitter.wap:294-300, emit/functions.wap:71-86).  
- **Becomes**: `layout_of(value_type(n))` at each form; typing writes every conversion as a `Prim`; the emitter  
  refuses a form without its type.  
- **Net**: core −150 to −250, +20 in typing. **Needs**: best after B6. **Tests**: the suite; every missing fact  
  shows as a refusal. **Size**: big.  

### B9. One packed form of a compiled unit  
- **Now**: the warm state (extensions/warm.wap) and a module's wap section (extensions/wasm/modules.wap) are one  
  thing written by two writers; the held types module is read a third way (compiler.wap, wasm/library.wap).  
- **Becomes**: the warm state is the wap section of the held library module: one writer, one bringer.  
- **Net**: extensions −100 to −150. **Needs**: lands alone right after a seed refresh. **Tests**: hello, self,  
  modules, native. **Size**: big.  

### B10. Typing in one pass  
- **Now**: the standard-module pass run again (core/pipeline.wap:202, :263-268 `standard_brought`,  
  `typed_modules`); a recursive body typed twice (analyze/types.wap:184 `called_unknown`); the dispatcher's rounds  
  (analyze/dispatch.wap:162-200, debts at :90, :92, :167).  
- **Becomes**: the environment knows its modules; a recursive function's header is typed first; overloads are  
  instances.  
- **Net**: core −90 to −120. **Size**: big, high risk.  

### B11. A persistent environment instead of take-backs  
- **Now**: the kernel's `mark`, `back_to`, `kept_if_given` (kernel/environment.wap:310-345); `taken_back`,  
  `kept_if`, `back_to` with a trail and a `kept` flag (core/analyze/holes.wap:190-215); 21 call sites in unify,  
  letters, inductives, kernel/inductive, prove/goals.  
- **Becomes**: `declared` gives a new environment with the declaration's number, or a refusal; a trial drops its  
  environment.  
- **Net**: kernel −60, core −26. **Needs**: S6 first (one spelling of the trial); the interviewer (kernel).  
  **Tests**: theory wide. **Size**: big.  

### B12. One compile value; hooks in one place  
- **Now**: `Language` is passed everywhere, yet typing has `TYPES` (23 fields) and module-level state sits in  
  analyze/dispatch.wap:37-42, calls.wap:179 `typed_readings` (typing writes it, format.wap:21 reads it),  
  errors.wap:27, :41, paths.wap:20, parse/operator_table.wap:186-189, format.wap:17 `format_depth`,  
  rules/templates.wap:153 `fresh_count`. Extensions enter three ways: `TYPES.prove`, `RULE_WORDS.shown`,  
  `build.bringers`.  
- **Becomes**: `TypeTerms` keeps the tables; `prove`, `proving`, `refused`, `rests`, `carried`, `shown` sit on  
  `Build` beside `bringers`; typing returns its readings; the counters are the census's to compute; the typed rules  
  are a function field of the state (S41's debt).  
- **Net**: core −40. **Tests**: the suite, census. **Size**: big, low risk, many files.  

### B14. Law and proof handling leaves the rule stage  
- **Now**: core/rules/stages.wap:156-194 `proofs_attached`, `law_proved`, `PROOF_WORD`, `LAW_WORD`.  
- **Becomes**: a module under prove/ that the stage calls through the hook of B12.  
- **Net**: core −35, extensions +35. **Tests**: laws_page, proof_page, theory_verify. **Size**: big.  

### B15. Conversions are declared functions  
- **Now**: built into `conversion` (core/analyze/fits.wap:184-240): bool to int (`COUNTING`, `counted`,  
  fits.wap:180-181, :261, calls.wap:379), the Subtyped, Narrowed, Boxed and Wrapped arms.  
- **Becomes**: each a declared function the typer finds by type and writes as a call.  
- **Net**: core −25, types +20. **Needs**: the subset structure for the subtype arms. **Tests**: conversion,  
  subtype, optional. **Size**: big.  

### B16. One lookup for primitives  
- **Now**: `primitive_code` (core/emit/primitives.wap:66-95) tests about 20 names and tables in turn (HELPERS,  
  TEXT_ROWS, MAP_FIELDS, TYPED_HELPERS, PRIMITIVES, ITEM_*, text operations); emitter.wap:176 tests FOREIGN and  
  DATA_ADDRESS_PRIM before it.  
- **Becomes**: one row per operation in kernel/primitives.wap, each with its builder.  
- **Net**: core −20. **Needs**: the interviewer. **Tests**: primitive_page, texts, lists,  
  maps, native. **Size**: big.  

### B17. int's operators declared once  
- **Now**: the types module's `prim i64.add/sub/mul` (types/prelude.wap:44-46) joined to the kernel's exact sums by  
  `INT_MEANINGS`, keyed by the wasm mnemonic (kernel/counting.wap:56); a third meaning in the fold  
  (kernel/primitives.wap:88-104), a fourth in the prover (prove/linear.wap); `literals_term`  
  (core/analyze/terms.wap:791) compares int literals through the row constant "prim i64.eq" where  
  `EQUAL_INTEGERS` exists.  
- **Becomes**: one declaration per word carrying its run row (`@runs`, which the reader attaches).  
- **Net**: kernel and types −30. **Needs**: the exact-int run work, its own topic. **Size**: big.  

### B18. Facts are looked up by number  
- **Now**: `enum Fact` (core/bindings.wap) names the facts, and `with_fact` and `fact_of` pass its text on to a scan of  
  a Key list comparing texts (core/stage.wap).  
- **Becomes**: a slot by the case's number. **Net**: 0; a speed win (facts cost about 7% of a compile). **Needs**: a  
  seed refresh after. **Tests**: the suite, the self-compile measure. **Size**: big.  

### B19. Identity by number from bind on  
- **Now**: `place_key` rebuilds a text (core/stage.wap:264), `definer_id` is a text (:274), `record_named` has 35  
  callers, a rule's identity is its printed text (rules/stages.wap:124, language.wap:98), the `·` name marks appear  
  40 times in the kernel.  
- **Becomes**: definer numbers; the core's own declarations as a record apart; rules keyed by id.  
- **Net**: core and kernel −60 to −90, about 500 lines touched. **Needs**: B18. **Size**: big, high risk.  

### B20. One runner for tests  
- **Now**: compile and run written five ways: test/wap/compile.sh:97 `ran`, run.sh:154 `one_run`,  
  test_native.sh:7 `native_ran`, test_self.sh:38 `self_built_ran`, scripts/coverage.sh:26 `covered`, plus  
  test/wap/scripted.wap; `wap test` only calls run.sh (extensions/native/commands.wap:34).  
- **Becomes**: one runner; in the end `wap test` in process against a baseline.  
- **Net**: scripts −40 now, about −150 with the in-process runner. **Needs**: S43. **Size**: big.  

### B22. Sum normal forms once  
- **Now**: prove/linear.wap:372-445 (`normal`, `sum_normal`, `minus_normal`, `negated_sum`,  
  `unknown_normal`) and `same_sum` (:365) beside monoid.wap:21-63 (`ordered`, `merged`, `rearranged`), which linear  
  already borrows from. `skeleton` (:383) walks the grammar without proofs for speed and stays.  
- **Becomes**: a monoid with a constant part; minus is an atom transform. The int tactic for `x != y`  
  (induction.wap:106-143) moves beside it.  
- **Net**: extensions −40. **Needs**: S26. **Tests**: theory_arithmetic, theory_verify, the verify wall time.  
  **Size**: big, high risk.  

### B23. Core names no library word  
- **Now**: typing spells words of the types module: `SYMBOL_WORD`, `SYMBOL_CASE` and the Node reading  
  (core/analyze/calls.wap:37-38, :369-373, :763-766; letters.wap:272); `GETTER_WORD` "get" (calls.wap:30),  
  `SET_WORD` (:28), `RAISE_WORD` (dispatch.wap:19); `#` and `!` (calls.wap:5, a debt); `TRUTHY`, `MISSING_WORD`,  
  `NOT_WORD` (conditions.wap:124-142); `PLUS`, `SLICE`, `built_by["list"]`, `["map"]` (data.wap:12-14, :83, :134).  
  The emitter knows the Node and Meta cases by name (core/emit/patterns.wap:119-166). A prover decodes the exact  
  premise shape core's loop walk writes (prove/bridges.wap:200-219 `round_facts`).  
- **Becomes**: the word declares its role by an annotation the typer asks for, as `@read` does.  
- **Net**: core 0 to −30. **Needs**: a decision on the mechanism, with three libraries that use it. **Size**: big.  

### B24. Raw words and `use` read from declarations  
- **Now**: `unparsed_written` (core/parse/raw.wap:20-27) splits every line on brackets, comments included;  
  `line_told` (core/pipeline.wap:69-75) finds `starts_with("use ")` before aliases apply.  
- **Becomes**: both read from the declarations of the file's environment (a parameter of type raw, phrase or word).  
- **Net**: core −15. **Tests**: dsl, modules, reader. **Size**: big.  

### B25. Step notes of finished theory work  
- **Now**: notes/coc-t5.md, coc-t5c-measures.md and coc-t6a4.md beside notes/coc-plan.md, about 280 lines.  
- **Becomes**: what a step decided lives in the wiki or in notes/theory.md; the step note goes.  
- **Net**: notes up to −280. **Needs**: the supervisor names the closed steps. **Size**: small, a decision.  

### B26. One rebuild of a term's parts in the kernel  
- **Now**: six walkers repeat the Apply/Lambda/Pi/LetIn/Projection rebuild: kernel/terms.wap `placed_all` (:238),  
  `bound_from` (:275), `with_levels` (:290); recursors.wap `contained`, `contained_under` (:206-221); nested.wap  
  `replaced`, `body_replaced` (:59-74). The last two pairs have no LetIn arm.  
- **Becomes**: `rebuilt(t, depth, f)` maps a term's parts, one deeper under a binder; each walker keeps its leaf arm.  
- **Net**: kernel −30. **Needs**: the interviewer; the speed measures (a closure in the hottest loop); S29  
  are its small forms. **Tests**: theory wide. **Size**: big.  

### B27. The kernel names no library word  
- **Now**: kernel/counting.wap:84-116 builds `list.count`, `list.map`, `list.fold` and `int.power` (:259) as terms,  
  claimed from types by `@kernel(…)` (types/list_items.wap:7, lists.wap:101, :137, memory_lists.wap:24,  
  prelude.wap:97); `LIST_COUNT` is "list.count" there and "list_count" in core/emit/lists.wap:18;  
  kernel/primitives.wap `RUNTIME_WORDS` names `equal(text, text)` and others, `WORD_LAYOUTS`/`WHOLE_BITS` name type  
  words; kernel/show.wap recognises Equal and int's cases by name where inductive.wap `is_equality` goes by shape.  
- **Becomes**: the functions are plain wap in types, entered by the ordinary path; `show` asks the environment.  
- **Net**: kernel −45. **Needs**: the interviewer. **Tests**: theory_prelude_checked, theory_elaborate.  
  **Size**: big.  

### B28. The built-in types are enums of the types module  
- **Now**: ten families declared by hand-built `inductive_declared` blocks: False, True (kernel/logic.wap:27-28),  
  Equal (equality.wap:25), count (counting.wap:125), int (:250), bool, list, subset (core/type_notation.wap:193,  
  :218, :232), pair, unit (core/analyze/courses.wap:38-39). types/equality.wap already writes `enum Equal …`, bound  
  to the built-in one by core/analyze/inductives.wap:210 `equality_bound`.  
- **Becomes**: the other nine written as enums in wap/types; `equality_bound` is the general "bound to the built-in  
  one". **Net**: large, kernel and core. **Needs**: the interviewer; B6. **Size**: big.  

## Core  

Finds in wap/core and wap/kernel alone, sorted by net core lines saved. None is covered by a one-type-world step  
unless its line says so.  

| id | what | net core | risk | size | owner |  
|---|---|---|---|---|---|  
| C38 | count's and int's functions and laws are wap source | kernel −150, types +80 | high | big, approved | wap-fable-match (after C64's match) |  
| C18 | one candidate table per call | −35 to −45 | high | big, approved, parked until C19 | |  
| C11 | a Fn is a Define with an internal name | −30 to −50 | high | big, approved, with C2's binder marks | define-lambda (card) |  
| C27 | a family's values are read once, no stand-in words | −30 to −40 | high | big |  |  
| C10 | an If is a Case of two arms on a bool | −25 to −40 | high | big, approved | wap-miner |  
| C40 | one function-value representation | −45 to −65 | med-high | big, a decision |  |  
| C19 | a lone narrowing goes through `converted` | −15 | med | small |  |  
| C28 | the kernel judges sorts; one "is a proposition" | −20 to −25 | med-high | big |  |  
| C2 | binding positions declared once per form | dropped: core +5, kernel +6 | — | dropped | — |  
| C29 | type accessors that are the kernel's | −14 | low | small | wap-worker-5 |  
| C30 | types compared as terms, not as printed text | −10 to −15 | med | big, site by site |  |  
| C20 | enum case calls through the chooser | −10 to −15 | high | big, interviewer |  |  
| C3 | one path state for narrowings and rebindings | −12 | med | small | wap-worker-4 |  
| C4 | `x[k]` is one word of the types module | −12, types +5 | med | small | wap-worker-4 |  
| C5 | one unit of compile state per file | −10 | med | big |  |  
| C31 | `type_text` is `show` with a naming hook | −10, kernel +3 | med | big |  |  
| C14 | refusals of forms that cannot arrive | 0 (probe: no) | low | small | parked |  
| C6 | refusals: one text per condition, a place on each | −8 | low | small | wap-worker-4 |  
| C7 | a Definition holds its Signature | −8 | med | big, low gain |  |  
| C44 | a class is a one-case enum in the emitter | −5 to −10 | med | big |  |  
| C13 | TYPES counters the environment already holds | −4 | med | small |  |  
| C32 | verify mode is one value; refusals kept once | −6, extensions −3 | low | small |  |  
| C8 | the program's signature lists are one record | −6 | low | small | wap-worker-4 |  
| C21 | the candidates counted once per call | none (measured −0.03%) | low-med | small |  |  
| C34 | `by_key` is the state's, not a parameter | −5 | med | big touch |  |  
| C15 | small dead clauses and twins | −5 | low | small | wap-worker-4 |  
| C22 | arity, placement, ranking and level filters once | −13 | low-med | small | wap-worker-5 |  
| C35 | Entering's two lists are one | −4 | low-med | small | wap-worker-5 |  
| C36 | ids kept, not found again by text | −3 | low | small | wap-worker-5 |  
| C54 | match patterns lowered to tests and binds once | −30 to −50, kernel +2 | high | big, after C10 | wap-miner |  
| C64 | the kernel's bool and Equal theorems are laws in wap/types | kernel −90, types +25 | high | big, approved | wap-fable-match |  
| C66 | `embedded` is a library word with a wiki section | −4, types +2 | low | small |  |  
| C67 | every currency symbol is read one way | −2 | low | small |  |  
| C65 | library words core names: small moves | blocked (B27, S54, C4, bug 27, seed) | low-med | small |  |  
| C63 | typer small shrinks | −20 | low-med | small |  |  
| C60 | effects, flow, scope and recursion small shrinks | −45 | low-med | small |  |  
| C61 | holes, inductives, dispatch and the machinery: small shrinks | −40, types +4, extensions −2 | low-med | small | wap-integrator-2 (simplify-safe; the dead bullets on dead-code) |  
| C56 | reader small copies | −10 | low | small |  |  
| C57 | the file is part of the position | −6, one walk less per file | med | small |  |  
| C58 | rule engine small shrinks | −19 | low-med | small | wap-integrator-2 (simplify-safe; Fired on dead-code) |  
| C47 | one lookup of a type's inductive facts | kernel −8, core −6, extensions −3 | low | small |  |  
| C48 | one "restore, even on a raise" word | kernel −9, core −10, types +5 | low-med | small, measure |  |  
| C50 | `alike` falls back to `same` | kernel −7 | low-med | small |  |  
| C51 | one map and one sides reader for levels | kernel −4, core −6 | low | small, measure |  |  
| C49 | positivity and the hypothesis walk one telescope | kernel −6 | med-high | small, careful review |  |  
| C52 | kernel small shrinks | kernel −17, core −3 | low | small |  |  
| C53 | the provers' law index leaves the Environment | kernel −4, extensions +4 | low | small |  |  
| C16 | kernel primitive rows no `prim` writes | −3 kernel | low | small |  |  
| C17 | `s.fixed` is read off the definer | −2 | med | small |  |  
| C23 | an argument typed once | 0, speed | low | small | wap-worker-5 |  

### C2. Binding positions declared once per form  
- **Now**: five walks each hard-code which parts of a form bind a name or open a scope: `definers_identified`  
  (core/analyze/definers.wap:33-37), `definitions_made_by` (variables.wap:31), `form_bound`'s Define, Fn, Set, For  
  and Case arms through `body_scope` and `looped_scope`, `effects_in`'s `Define => ø` (effects.wap:176), `names_it`'s  
  `Fn => no` (rules/lowering.wap:187).  
- **Becomes**: kernel/forms.wap marks the binder holes of each form; stage.wap gives `binders_of(n)` and  
  `scoped_parts(n)`; the walks read them.  
- **Dropped**: each walk does its own thing at the binder positions (Define's type body and depth, Set's global  
  scope, For's looped scope, Arm's pattern variables, Fn's own id), so a table of positions beside each pattern's  
  holes is a second list plus a dispatch in every walk: estimated core +5, kernel +6. Binder marks in hole types go  
  with C11 (define-lambda); `definitions_made_by` ends in the walker's default arm.  

### C3. One path state for narrowings and rebindings  
- **Now**: core/analyze/flow.wap:61-92 `parts_met`/`met` saves, restores and meets `f.bound`;  
  conditions.wap:45-51 `present_typed` saves and restores `f.present` by hand; conditions.wap:40 states for findings  
  the rule flow.wap:79 states for bindings (where one part alone finishes, its state goes on); `if_typed`  
  (conditions.wap:36) and `case_typed` (matching.wap:20, :54) compose both; an assignment drops findings at  
  types.wap:720 apart from flow.wap:47 `rebound`.  
- **Becomes**: a `Path { bound, present }` on the frame; `parts_met` keeps both.  
- **Net**: core −12. **Needs**: S32. **Tests**: optional, pattern_page, subtype, loops. **Size**: small to medium.  

### C4. `x[k]` is one word of the types module  
- **Now**: `item_typed` (core/analyze/data.wap:158-170) branches on a map's key type, a range (slice), an int (the  
  offset by one), then `#`; the words exist: `#` and `set` (types/list_items.wap:14, :16), `get`  
  (types/maps.wap:110).  
- **Becomes**: overloads `item(xs: list<T>, k: int)`, the text one, `item(m: map<K, V>, k: K)`, the slice, an `any`  
  one for keys known at run time; `item_typed` is one `word_called`.  
- **Net**: core −12, types +5. Part of B23's direction. **Tests**: indexing_page,  
  maps_page, ranges, string_page, the speed measure. **Size**: small.  

### C5. One unit of compile state per file  
- **Now**: `Language` (core/language.wap:50) keeps five maps by file (`grammars`, `operated`, `modules`, `lowered`,  
  `unparsed`), four keyed by the file as written and `modules` by its normalized path; `Operated` (:53) is already  
  a per-file memo of four stage outputs. Readers: pipeline.wap (24), extensions/warm.wap (4), rules/stages.wap:165,  
  extensions/wasm/modules.wap:178. `rules_of` (language.wap) is an if-chain over three rule lists.  
- **Becomes**: one `Unit` per normalized path with a slot per stage output; the rule lists one list by stage.  
- **Net**: core −13. **Needs**: B9, B12; a seed refresh (the warm state's shape). **Tests**: hello, self, modules,  
  native. **Size**: big. Stages as one fold: no gain, only three of them are Node to Node.  

### C6. Refusals: one text per condition, a place on each  
- **Now**: one text built in several places: "this function was never placed" (core/emit/functions.wap:44, :132,  
  :141); "…settles to …, which it cannot hold" (analyze/letters.wap:54, :67); "…narrows no type"  
  (analyze/shapes.wap:24, :138); "this name is read before any value is given to it" (types.wap:673 and  
  emit/places.wap:96, the emitter's unreachable once typing refuses). A refusal a user reads raised without a place:  
  inductives.wap:108, :243, :303; letters.wap:54, :67. Bare `raise` 29 times in core beside `refused(node, text)`.  
  Three "try …; yes catch no" sites (types.wap:411, calls.wap:191, fits.wap:183).  
- **Becomes**: one helper per repeated text; a user's refusal takes its Node; an internal one is `internal(why)`;  
  the three try sites use S32's `tried`.  
- **Net**: core −8. **Tests**: errors, enum_page, letters. **Size**: small.  

### C7. A Definition holds its Signature  
- **Now**: `Definition` (core/analyze/names.wap:13) is a lossy copy of `Signature` (core/bindings.wap:72):  
  `library_words` (scope.wap:67-71) turns `parameters` into a count and `result` into a level; scope.wap:361  
  rebuilds one field by field.  
- **Becomes**: `Definition { signature, depth, owner }`. **Net**: core −8 for 45 touched reads.  
  **Size**: big; take it only with B19.  

### C8. The program's signature lists are one record  
- **Now**: `typed_by_rules` (core/rules/typed.wap:31), `typed_program` (analyze/types.wap:237) and `typed_among`  
  (:240) pass up to six `list<Signature>` by position under names that change on the way.  
- **Becomes**: `Program { library, own, written, runs }`, built once in the pipeline. **Net**: core −6.  
  **Tests**: hello, modules. **Size**: small.  

### C10. An If is a Case of two arms on a bool  
- **Now**: If and Case each have an arm in nine walks: core/analyze/scope.wap:94, :98; variables.wap:39, :42;  
  fits.wap:247-248; types.wap:323, :328; terms.wap:357-358; recursion.wap:45, :55; emit/emitter.wap:158, :161.  
  terms.wap already reads a bool Case as an If (`truth_arm`), conditions.wap:173 already builds a Case from an If.  
- **Becomes**: lowering writes `if` as the Case on bool; the emitter keeps a fast path for a bool subject.  
- **Net**: core −25 to −40. **Needs**: the speed measure (approved to build). **Tests**: the  
  suite. **Size**: big.  

### C11. A Fn is a Define with an internal name  
- **Now**: paired Define and Fn arms in 14 core files, about 35 arms (scope 4, variables 5, emit/erasure 4, emitter  
  3, terms 3 and others).  
- **Becomes**: Define alone: lowering writes a function value as a Define under an internal name (Lambda).  
- **Net**: core −30 to −50. **Needs**: binder marks in hole types, C2's dropped table folded in (the card is define-lambda). **Tests**: the suite. **Size**: big.  

### C13. TYPES counters the environment already holds  
- **Now**: `TYPES.defined`, `assumed` and `effects` are written by core (analyze/terms.wap, analyze/effects.wap) and  
  read by the census alone; `TYPES.words` keeps the spelling of a word whose key differs from it.  
- **Becomes**: the three counters counted by the census from the environment.  
- **Net**: core −4. **Tests**: census, effects. **Size**: small.  

### C14. Refusals of forms that cannot arrive  
- **Now**: lowering refuses any `{…}` item that is not `Key(name, Op.Colon, value)` (core/rules/lowering.wap:197-200  
  `field_lowered`) and every later builder of a curly list builds Keys only, yet a `_ =>` refuses again at  
  analyze/scope.wap:348, data.wap:68, :132, :137, emit/places.wap:55, :65; `NOT_A_FIELD` and `NOT_AN_ENTRY`  
  (core/errors.wap:16-17) are then unread. Fallbacks the form's declared hole types rule out: fits.wap:247 (a  
  Case's arms are Arms), fits.wap:301 and emit/emitter.wap:217 `try_code` (a Try's handler is a Fn),  
  emit/patterns.wap:33 `arms_code`, lowering.wap:61 `variable_named` (filtered at :55), emit/host.wap:49, :76,  
  terms.wap:438; assertions that cannot fire at calls.wap:439, types.wap:332.  
- **Probe**: a match on Node must cover every form, `match n { Key(key, Op.Colon, value) => value }` is refused by  
  covering; the `_ =>` arms go only where the parameter is typed as the form (`entry: Key`, `handler: Fn`), which  
  moves the narrowing to each caller over a plain Node list. **Net**: 0 until the curly-list builders give  
  list<Key>, a Try's handler a Fn. **Parked** on that typing.  

### C15. Small dead clauses and twins  
- `equated` (core/analyze/scope.wap:422): its `Key(…) if op as text == "=="` arm always gives ø, no `Op` spells `==`.  
- `spread_alone` (calls.wap:223): the round-and-comma clause cannot hold, a comma group lowers to a square list.  
- `pattern_of` (matching.wap:199) and `arm_pattern` (terms.wap:694) are one function.  
- `dotted_text` (terms.wap:496-499) and `dotted_words` (declarations.wap:117) read one dotted name.  
- `definitions_made_by` (variables.wap:30-46) has no Try arm, against its own rule that a Set inside another form  
  is the Block's.  
- **Net**: core −5. **Tests**: binding, calls, matching, modules. **Size**: small.  

### C16. Kernel primitive rows no `prim` writes  
- **Now**: kernel/primitives.wap:20 `f64.abs`, :25 `i32.eqz`, :28 `unreachable`, :32 `memory.size`: no `prim` in  
  wap, lib, the tests or the wiki names them; `"unreachable"` in types/effects.wap:14 `FAILING_OPERATIONS` goes  
  with its row.  
- **Net**: kernel −3, types −1. **Needs**: the interviewer's nod (a shrink). **Tests**: hello, native. **Size**: small.  

### C17. `s.fixed` is read off the definer  
- **Now**: written and read only in `name_set_typed` (core/analyze/types.wap:561, :575), a list keyed by text that  
  says whether a variable's first assignment wrote a type or `let`.  
- **Becomes**: read from the name's definer (`defined_at`). **Net**: core −2. **Tests**: binding, variable_page.  
  **Size**: small.  

Checked and clean: every fact constant of stage.wap and pipeline.wap has a writer and a reader; every Prim name the  
emitter, effects and terms test has a producer but C16's; `TypingState`, `Language`, `Build` and `Operated` have no  
unread field; format.wap's fallback is live (it prints kernel forms in errors). For stays beside While: the count  
walk proves its end (S28).  

### Calls (core/analyze/calls.wap, dispatch.wap, function_values.wap)  

One function picks a definition, `chosen_definition` (calls.wap:462), behind two doors: `call_typed` (:95) and  
`call_chosen` (:187). Method calls, block arguments, operators, class makers and function-value calls are desugared  
before it. What repeats is around it.  

### C18. One candidate table per call  
- **Now**: `Candidate` (calls.wap:541) holds the converted places only. `conversion(argument, parameter)` is worked  
  out five to seven times per definition and place, with another accepted set each time: `takes`, `argument_taken`,  
  `takes_fitting` (:508-523), `converted_at` (:549), `type_converts` (:569), `takes_as_given` (:263),  
  `candidates_of` (:542), `arguments_fitted` (:376); in dispatch.wap `counted_for` (:60), `tested_places`,  
  `tested_fit`, `takes_held`, `tested_taking` (:257-272), `taking_of` (:129); `all_fit` (data.wap:121), `does_as`  
  (calls.wap:700), `either_takes` (:650). `letters_bound` runs about four times per candidate (:514, :543, :377,  
  and `letters_settled` from `shaped_typed` :845). Each branch of a dispatcher is a `named_call` that runs the whole  
  static choice again.  
- **Becomes**: `Candidate { definition, letters, ways: list<Conversion?> }` built once per counted definition.  
  Fitting, ranking and converting read it. The static choice is the top candidate whose ways are all static; the  
  dispatcher is the ranked candidates whose other ways are Checked or Narrowed, tested at exactly those places, each  
  branch calling its definition directly.  
- **Net**: core −35 to −45, and compile time. **Needs**: C19; it is additional to the one unifier (which changes what  
  `letters_bound` calls, not how often) and to B10 (the rounds). Function values are still fitted after the plain  
  arguments (:504-507). **Tests**: overloading, calls, functions_calls, trait_page, lambda_page, check, subtype,  
  theory_overloads. **Size**: big.  

### C19. A lone narrowing goes through `converted`  
- **Now**: a call of the one definition taking a subtype has a path of its own: `lone_narrowing` (dispatch.wap) and  
  `settled_directly` (calls.wap, a second `function_typed`), though `converted` already does `narrowed_call`.  
- **Becomes**: where one definition takes the count, the choice accepts Narrowed ways and `arguments_fitted` uses  
  `converted` there.  
- **Net**: core −15. **Tests**: check, subtype, subtype_laws, laws_page. **Size**: small.  

### C20. Enum case calls through the chooser  
- **Now**: `case_call_typed` (types.wap:749) has its own typing loop (:767), `case_made`/`case_bound`  
  (fits.wap:115, :140), `holder_bound`, `field_checked`; `case_made` already builds a Signature of kind Case.  
- **Becomes**: a case is a definition the chooser picks. **Net**: core −10 to −15. **Needs**: C7, B6; the  
  interviewer. **Tests**: enum_page, records, proof_page, universe. **Size**: big.  

### C21. The candidates counted once per call  
- `call_chosen` (core/analyze/calls.wap) finds its candidates three times: twice through `chosen_definition`, once  
  for `lone_narrowing`; `proved_given` (laws.wap) flattens the scopes again. Found once and passed to all four: core  
  +1 (function_values.wap names its scopes), self 558.33 G vs 558.48 G (−0.03%). The scopes `call_typed` counts by  
  change before `call_chosen` (owned_first, a compound's operator), so its `by_count` cannot be passed down.  
- **Net**: no gain, measured. **Size**: small.  

### C22. Arity, placement, ranking and level filters once  
- Arity: `takes_count` (calls.wap:292) reads the Define's defaults; ten other places compare `#parameters` by hand  
  (`own_words` :429, `words_missing` :657, `does_as` :699, `passed_types` :744, `taken_alike` :643,  
  `value_function_typed` letters.wap:307, `typed_call_through` function_values.wap:93, `exported_dispatchers`  
  dispatch.wap:99, `levelled_type` calls.wap:972, the case at types.wap:757). A `required` count on Signature and  
  `takes_count(signature, n)`. −3.  
- An instance places its fields by name itself (data.wap:24-26, `defaulting` :60-62): `arranged_in` (calls.wap:279)  
  over the constructor's parameters. −4.  
- `most_specific` (calls.wap:536) is the candidates `ranked` (:583) counts no better one for; the comment at :580  
  says the static choice takes `ranked`'s first, which it does not. −3.  
- `implicit_typed` (calls.wap:157-159) and `levelled_type` (:972-974) each filter by a written level: one  
  `level_fitting`. −3.  
- **Net**: core −13. **Tests**: functions_calls, records, class_page, overloading, universe_page. **Size**: small,  
  a commit per bullet.  

### C23. An argument typed once  
- **Now**: function_values.wap:66 types the called value and :76 passes its untyped node on to be typed again  
  (`make(1)(2)` types `make(1)` twice); calls.wap:126-127 types the receiver, then the whole call with it in front;  
  calls.wap:143-144 types what `word_called` already typed; calls.wap:191 runs `chosen_definition` in a try, then  
  again at :193.  
- **Becomes**: the typed node is passed on (`marked_typed`). **Net**: 0, compile time. **Tests**: lambda_page,  
  records, map_helpers. **Size**: small.  

### Types and terms (core/type_notation.wap, core/analyze/terms.wap)  

### C27. A family's values are read once, no stand-in words  
- **Now**: typing writes a family's value arguments as words keyed "function named X" (`index_term`,  
  type_notation.wap:713; `function_word`, `NAMED_FUNCTION_MARK`, `function_word_name`, :718-725); terms.wap undoes  
  it: `word_given` (:205), `reads_values` (:208), `place_function` (:215-222, which finds the function by its text  
  and so ignores overloads), `value_term` (:199, typing the value again in a frame `reading_frame` :280 rebuilds),  
  the family branch of `kernel_headed` (:239-248), `frame_reading` (:227). `kernel_result` (:174) is cached  
  nowhere: its four callers (terms.wap:131, :300, :536, calls.wap:895) each retype the values, and  
  `instances_keyed` builds a whole map per call.  
- **Becomes**: typing reads each value argument once into a kernel term under the parameters' Locals  
  (`parameters_locals`).  
- **Net**: core −30 to −40. **Tests**: theory_elaborate,  
  theory_values, proposition_page, quotient_page. **Size**: big.  

### C28. The kernel judges sorts; one "is a proposition"  
- **Now**: type_notation.wap:754-785 `universe_of`, `constant_sort`, `applied_universe`, `binders_of`,  
  `judged_universe`, `judged_type`, `in_prop` are a second judge of sorts beside the kernel's  
  `level_of` and `is_proposition` (kernel/typing.wap:147); with conditions.wap:130 and terms.wap:847 the question  
  has five forms. Callers of `universe_of`: calls.wap:164, :965, types.wap:370, emit/erasure.wap:29, :55, :56.  
- **Becomes**: the kernel's two answer all. **Net**: core −20 to −25. **Tests**: universe_page,  
  proposition_page, theory_logic, theory_layouts. **Size**: big.  

### C29. Type accessors that are the kernel's  
- **Now**: `parts_of` (:413) is  
  `arguments`, `spine` (:389) `[head] + arguments`; `word_id` (:308) is `constant_id`; `binders_of` (:780) is  
  `binders_counted`; `arrow_parts` (:675) a second copy beside `domains_of`; `base_of` and  
  `base_or_self` (:452-453) one function over an optional; `named_constant` (terms.wap:638) is `constant_of`;  
  `kernel_header` (:288) is `kernel_type(type)!`; `as_written` (terms.wap:232) an identity passed once.  
- **Net**: core −14. **Needs**: a `wap rename` told to the fleet. **Tests**: theory, letters, subtype_page, hello.  
  **Size**: small.  

### C30. Types compared as terms, not as printed text  
- **Now**: about 21 places compare `type_text(…)` or `type_word(…)` with a word's text: fits.wap:68, :228, :359;  
  letters.wap:28; calls.wap:312, :652; inductives.wap:81, :94, :148; dispatch.wap:335; type_notation.wap:505, :517,  
  :546, :627, :629; emit/functions.wap:76, equality.wap:19, values.wap:136, :198, places.wap:16; types.wap:345.  
  Letters are substituted by text (letters.wap:331 `type_keyed(type_text(type), bound)`), which forces the guard at  
  terms.wap:164; `TYPES.found` keeps letter names as text (inductives.wap:200, read at fits.wap:155). More finds by  
  text: `function_named(name: text)` (terms.wap:629, the first instance of that name), `field_term` and  
  `instance_term` (:428, :436), `items_called` (recursion.wap:253).  
- **Becomes**: terms or word ids compared; letters keyed by their word's id; the `X_TYPE` texts kept only for these  
  fold into the `CORE_WORDS` rows.  
- **Net**: core −10 to −15, compile time. **Needs**: C13. **Tests**: records, enum_page, letters,  
  conversion, errors, native. **Size**: big, each site small.  

### C31. `type_text` is `show` with a naming hook  
- **Now**: two printers of a Term: the kernel's `shown_in` (kernel/show.wap:28) and `type_text` with  
  `failable_text`, `types_text`, `parameters_text`, `family_text`, `value_shown`, `universe_text`  
  (type_notation.wap:482-507, :611-614, :650-655, :752), which falls back to `shown` twice.  
- **Becomes**: `Showing` takes `named: (Term) -> text?`, tried first on each subterm; `type_text` is that hook. The  
  whole-text mode stays stable: it is a key (`signature_key`, stage.wap:277) carried modules read.  
- **Net**: core −10, kernel +3. **Needs**: the interviewer. **Tests**: every error text.  
  **Size**: big.  

### C32. Verify mode is one value; refusals kept once  
- **Now**: `TYPES.refused` (ø means a build), `TYPES.prove` and `TYPES.proving` are set and reset together  
  (prove/laws.wap:80-93); `TYPES.rests` is keyed like `refused` (types.wap:289-294);  
  `REFUSED_PROOFS.names` a third record (laws.wap:90, goals.wap:162); `s.refusals` already holds each message with  
  its place.  
- **Becomes**: `TYPES.verifying: Verifying? { prove, refusals }`; `proving` goes (terms.wap:993's guard repeats  
  `proof_by`'s own ø at :599).  
- **Net**: core −6, extensions −3. **Needs**: with B12. **Tests**: theory_verify, laws_page, theory_effects.  
  **Size**: small.  

### C34. `by_key` is the state's, not a parameter  
- **Now**: 16 signatures, `Entering.by_key` and `Joining.by_key` (effects.wap:52) carry a map derived from  
  `s.functions`, rebuilt at terms.wap:221, :227, calls.wap:895, inductives.wap:128.  
- **Becomes**: `s.by_instance`, kept where `s.instances` is. **Net**: core −5, compile time. **Size**: 86 mentions.  

### C35. Entering's two lists are one  
- **Now**: `binders` and `variables` (terms.wap:315) run in step, with a raise when they do not (:319) and index  
  arithmetic in `binder_place` (:338-341).  
- **Becomes**: one list of `Binding(key, variable)`. **Net**: core −4. **Tests**: theory wide. **Size**: small.  
  Entering stays apart from the frame: one is typing's changing state of a body, the other the kernel's context of  
  a subterm.  

### C36. Ids kept, not found again by text  
- `condition_name` (terms.wap:1016) rebuilds "<key> holds" for `named_id` (:931, :983) where `subset_assumed`  
  (type_notation.wap:336) had the id: `Subtype.holds: int`.  
- `taken_apart` (recursion.wap:102, :108) goes id, key text, `declaration(name)`: `declared_at(env,  
  constant_id(head(domain)))`.  
- **Net**: core −3. **Size**: small.  

### Emit and the kernel's numbers  

### C38. count's and int's functions and laws are wap source  
- **Now**: kernel/counting.wap builds by hand count's functions (:132-158: predecessor, is_zero, add, subtract,  
  multiply, compared, equals, at_most, power, remainder, divide), int's (:246-294), their helpers (:296-327), the  
  measure laws (:160-190) and the subtract proofs (:217, :226-240). A law proved by cases in source exists  
  (test/wap/test_theory_elaborate.wap, `law double_even(n) := match n {…}`).  
- **Becomes**: plain wap in wap/types, a match lowered to the recursor by the ordinary path; the kernel keeps the  
  shortcut's binding by name. The fixing theorems stay generated (`shortcut_statements`, `computed_proof`).  
- **Net**: kernel −150, types +80. **Needs**: B28, B27, B6; the interviewer; the Lean export reads Int.add by  
  cases. It absorbs S50 and S56. **Tests**: theory_arithmetic, theory_measures, int_page, proof_page. **Size**: big.  

### C40. One function-value representation  
- **Now**: two, each with a GC and a memory-build branch: a value of its own type, a struct of its captures called  
  directly (`function_value_index` emit/values.wap:143; `closure_of`, `closure_of_type`  
  emit/function_values.wap:90-91; `captures_loaded` :25), and a signature value, a function slot with anyref  
  captures, an adapter and `call_indirect` (values.wap:151-168, function_values.wap:43-81); typing keeps both too.  
- **Becomes**: the signature struct alone.  
- **Net**: core −45 to −65 (emit −25, typing −20 to −40). **Needs**: a decision: direct calls and specialization go,  
  so the speed benchmarks decide. **Tests**: closure_page, lambda_page, functions, native. **Size**: big.  

### C44. A class is a one-case enum in the emitter  
- **Now**: two constructors (`instance_code` emit/places.wap:60-64, `case_value_code` patterns.wap:150-158), two  
  field equalities (`records_compared` equality.wap:63-67, `fields_compared` :55-61), two tag schemes (`class_tag`  
  a name hash, values.wap:223; `declared_tag` an index over every enum, patterns.wap:170-173).  
- **Becomes**: one tagged-struct constructor, one equality, one tag scheme.  
- **Net**: core −5 to −10. **Needs**: B6; `case_numbered` (primitives.wap:63) wants consecutive tags.  
  **Tests**: enum_page, class_page, equality, matching, modules. **Size**: big. See "Bugs to probe" 12.  

Already one path, left: the emitter's structured blocks (`labelled`, `if_code`, `looped`, `jump`); boxing (one box  
per type word, shared by `any` and optionals); maps over lists; `section(id, items)`; compute.wap (no rule fires on  
a constant's name); magnitude.wap; the places table of types (a fact is a Node and cannot hold a Term).  

Looked at and left: `form_typed`, the emitter's `code`, `block_term` and `term_of` give each form its own action;  
the 256 `?? return ø` chains are one expression each; `TypedFunction`, Candidate, Deferred, Dispatch, Obligation  
each hold other data.  

### The kernel's rules  

### C47. One lookup of a type's inductive facts  
- **Now**: `match ….kind { Inductive(facts) => facts; _ => … }` is written in `structure_facts`  
  (kernel/environment.wap:152-158), `block_of` (kernel/inductive.wap:236-239), `reflexive_case` (:270-273),  
  `inductive_facts` (kernel/nested.wap:91-94), core/analyze courses.wap:53-56, sizes.wap:22-25,  
  recursion.wap:103-104 and prove/introduction.wap:26-29. `reflexive_case(e, eq)` is  
  `case_constant(…, eq, 1)` (nested.wap:125), whose Checker is read for `.environment` alone; `container_cases`  
  (nested.wap:120-123) has one caller.  
- **Becomes**: one `inductive_facts(e, t)` in environment.wap; `block_of` is it `?? refused(…)`, `structure_facts`  
  a filter over it, `case_constant(e, type, place)` serves both.  
- **Net**: kernel −8, core −6, extensions −3. **Needs**: nothing; before B27, B28. **Tests**: theory,  
  theory_nested, theory_recursors_wanted. **Size**: small.  

### C48. One "restore, even on a raise" word  
- **Now**: save, try, on a raise restore and raise again, restore: `within_steps` (kernel/environment.wap:430-439),  
  `deeper` (:441-450), `elaborated_over` (core/analyze/holes.wap:64-71), types.wap:386-389, rules/typed.wap:44-48,  
  analyze/terms.wap:145 (`kept_if_given` is B11's).  
- **Becomes**: a types word `ensured(computation, restore)`.  
- **Net**: kernel −9, core −10, types +5. **Needs**: S6; the speed measure (`deeper` runs on every iota).  
  **Tests**: theory, theory_arithmetic. **Size**: small.  

### C49. Positivity and the induction hypothesis walk one telescope  
- **Now**: `positive` (kernel/inductive.wap:170-183) computes a field's type and recurses under each Π;  
  `judged` (kernel/recursors.wap:54-64) repeats the walk and shares its name with the Checker's field `judged`  
  (environment.wap:390).  
- **Becomes**: the walk (`telescope`) lives in inductive.wap; `positive` is three checks over its result: a domain  
  holding a block type is refused, a rest holding none is not recursive, `occurrence == 0` is refused.  
- **Net**: kernel −6. **Needs**: S48; a careful review (the trusted positivity check). **Tests**: theory_nested,  
  theory_recursors_wanted, theory. **Size**: small.  

### C50. `alike` falls back to `same`  
- **Now**: `equal_by_rules` tries `same` before `alike` (kernel/equal.wap), so `alike`'s Numeral and Free arms  
  repeat it.  
- **Becomes**: `_ => same(a, b)`.  
- **Net**: kernel −7. **Tests**: theory, theory_elaborate. **Size**: small.  

### C51. One map and one sides reader for levels  
- **Now**: `level_with` (kernel/terms.wap:71-77) and `level_filled` (core/analyze/holes.wap:111-120) are one  
  five-arm rebuild differing at Parameter; `level_open` (terms.wap:63-69), `level_parameters`  
  (kernel/levels.wap:89-95) and `level_parts` repeat the Max and Imax arms.  
- **Becomes**: `level_mapped(level, f)` and `level_sides(level)`, the level's `parts()`.  
- **Net**: kernel −4, core −6. **Needs**: B26; the speed measure (`level_open` runs in every `universe()`).  
  **Tests**: theory, universe_page. **Size**: small.  

### C52. Kernel small shrinks  
- `mentions(t, names)` (kernel/inductive.wap:199-203) has no caller; every call takes show.wap:92's. −5.  
- `Quotients.former` is never read and `.made` once (compute.wap:148): `kind is Quotient` on the head's  
  declaration answers it; `quotients_declared` asks `named_id(e, QUOTIENT)`. −5. Tests: theory_quotients_wanted.  
- `sort_level(c, computed(c, X))` six times in typing.wap (:94, :99, :102, :150, :189) and by hand at  
  inductive.wap:122-125: `sort_level` computes its term and takes the rule; `imax_level` (levels.wap:39) has one  
  caller. −5.  
- `field_of` (compute.wap:134-140) finds `case_fields` again by hand; `structure_eta` (equal.wap:130) and  
  `quotient_step` (compute.wap:148) each test head and argument count. −2.  
- core/analyze/terms.wap:761 `minor_of` and recursion.wap:106 `recursive_enum` compute the recursive fields  
  `InductiveFacts.recursive` holds. core −3.  
- Speed, no lines: `is_zero(simplified(l))` is `is_zero(l)` (typing.wap:124, :147, :190, every `equal`);  
  nested.wap:48 builds hypotheses to count binders where `binders_counted` (terms.wap:258) counts.  
- **Net**: kernel −17, core −3. **Tests**: theory, theory_universes, theory_structures. **Size**: small, a commit  
  per bullet.  

### C53. The provers' law index leaves the Environment  
- **Now**: `law_heads` and `laws_read` (kernel/environment.wap:205-208) are read and written by  
  prove/linear.wap:79-108 alone, which skips laws taken back by asking `declared_at` (:94).  
- **Becomes**: the index is the prover's own state.  
- **Net**: kernel −4, extensions +4. **Needs**: S50. **Tests**: theory_arithmetic. **Size**: small.  

Already one path in the kernel, left: one Declaration with a kind; one typing arm per shape; each computation rule  
written once (`computed`, `computed_folded`, `unfolded`, the lazy delta loop; iota; projections; quotients; K);  
mutual, nested and indexed blocks on one path; `level_same` (syntax) beside `levels_equal` (meaning). Double checks  
that stay: `recursors_made` types each recursor again, written cases are typed after the plain check,  
`declared_together`'s invariant, `closed()` before typing.  

### The reader and the rule engine  

### C54. Match patterns lowered to tests and binds once  
- **Now**: the walk over a pattern (a name, a case with parts, a list with a rest, a literal, an inverse) is written  
  for typing (core/analyze/matching.wap:66-123 `pattern_typed`, `list_pattern_typed`, `case_pattern_typed`) and  
  for emitting (core/emit/patterns.wap:44-133 `names_any`, `field_parts`, `item_part`, `shape_test`,  
  `pattern_test`, `names_held`, `seen`). `fits_any` (matching.wap:191) and `names_any` (emit/patterns.wap:44) are  
  one body. The coverage walk (`unmatched`, matching.wap:128-183) is a third and stays.  
- **Becomes**: typing writes each arm as a test, its binds and its result (a tag test, an unwrap and a list count  
  as Prims; the rest Get, Set and calls), in the one choice form C10 leaves; emit/patterns.wap keeps no pattern  
  logic.  
- **Net**: core −30 to −50, kernel +2. **Needs**: C10, B8. **Covered**: OTW 7 (match-on-kernel-cases) reads the  
  same patterns; do this with it. **Tests**: matching, matching_lists, pattern_matching_page, enum, theory.  
  **Size**: big. The `fits_any` twin (−1) goes at once.  

### C56. Reader small copies  
- A comment's start is tested at core/parse/reader.wap:63-64, layout.wap:133 and raw.wap:75: `comment_at`.  
- `r.line += 1; r.line_start = …` at layout.wap:106-107, reader.wap:133, atoms.wap:161-162, raw.wap:43:  
  `line_passed(r, at)`.  
- The bracket depth scan of `bracket_end` (lexemes.wap:35-47) is written again in `phrase_text` (raw.wap:60-64):  
  one scan taking a stop test.  
- `written_fields` (core/analyze/lowering.wap:157) is `row_items` (core/stage.wap:492) applied to its items.  
- **Net**: core −10. **Tests**: reader, comments_page, significant_whitespace_page,  
  interpolation. **Size**: small.  

### C57. The file is part of the position  
- **Now**: position and file are stamped together in `placed_like` (core/stage.wap:43-49) and `moved_to` (:51-54);  
  the reader's `filed` (core/parse/reader.wap:37-41) walks the whole tree to add the file; `positioned_like`  
  copies line and column alone.  
- **Becomes**: the Reader holds the file and `added()` stamps it; `positioned_like` copies it.  
- **Net**: core −6 and one walk less per file. **Needs**: `left_by` (core/rules/stages.wap:82) keeps the reading  
  file on purpose. **Tests**: errors, modules, reader, hello. **Size**: small.  

### C58. Rule engine small shrinks  
- A hole's kind is compared by spelling 11 times while matching (matcher.wap:53, :55, :127, :128, :145, :154,  
  :162, :177; patterns.wap:95, :98; templates.wap:65): an `enum HoleKind` in the Matcher, decided when the  
  pattern is compiled; faster on `of_shape`. −5. Needs S20.  
- Six leaf arms of lowering (core/analyze/lowering.wap:68-73) each give `n`: one default arm. −5.  
- `PATTERN_HOLES` is the `$` holes of `PATTERN_TAKEN` (patterns.wap:199, read :217, scope.wap:296);  
  one table is enough. −2.  
- Twins: `CASE_DOT` (patterns.wap:38) and `CASE_MARK` (type_notation.wap:107); `"=>"` as `RULE_ARROW`  
  (stages.wap:30), `FUNCTION_ARROWS` (lowering.wap) and `ALIAS_ARROWS#1` (operator_table.wap:17). −2.  
- Six "until nothing changes" loops (stages.wap:304, declared.wap:23, letters.wap:81, dispatch.wap:172,  
  effects.wap:231): one `until_settled(step, limit)` with one refusal. −3, and every loop has a limit.  
- `Matcher.declarations` is the language's list captured at compile and changed in place by  
  `declared_rewritten` (declared.wap:18): `matches` takes the language. 0.  
- **Net**: core −19. **Tests**: rules, typed_rules, declaration_page, pattern_page, hello. **Size**: small, a  
  commit per bullet.  

Already one path, left: the three rule stages (one walker, one `rule_applied`, one matcher, one termination check;  
the stage of a hole is the Matcher's); law patterns and text holes reuse the matcher and the reader; reserved words  
are read off the rules. Lowering as rules gives no lines now: it needs alternation in a pattern (which also ends  
the copies at sugar/definitions.wap:31-34, :59-60 and sugar/records.wap:134), a template that writes a fact and a  
hole asking a compiler predicate. A hole whose type is a hole, `($v: $name)`, is what sugar/types.wap:9-10 lacks.  

### Effects, flow, scope and recursion  

### C60. Effects, flow, scope and recursion small shrinks  
- `enum Way { Through(course); Without(reason) }` (courses.wap:48): no payload is read, both callers  
  (recursion.wap:50-52, :95-97) map Without to ø, `course_applied` builds the names again by text (:137, :150);  
  `taken_apart` (recursion.wap:102-105) repeats `course_of`'s first checks (courses.wap:53-58). `course_of` gives a  
  name or ø. −8. Needs C36.  
- `pattern_variables` (scope.wap:318-329) has seven arms that exist for the refusal at :328, written again at  
  emit/patterns.wap:93; its Symbol test repeats `pattern_bound`'s (:277). `_ => []`, one `is_new_name`, the refusal  
  once where patterns are typed. −7. Needs C54.  
- sizes.wap:29-32, :41-42, :43 build the motives, the recursor's call and the Declaration that courses.wap's  
  `container_motives` (:95-98), `recursor_into` (:86-89) and `made_of_binders` (:113-116) build: the three take a  
  `Making`. −6.  
- Walks that are the walker's: `late_reads_of` (variables.wap:136-137), `parts_named_bound` (scope.wap:217-220),  
  `captured_definers` (scope.wap:473-476), emit/host.wap:70 `globals_named` (a second meaning of the name at  
  variables.wap:145). −7.  
- `read_bound`, `bound_place`, `bound_named` (flow.wap:32-38) are one `bound_named(place, name, definer)`;  
  `rebound_definer` (:23-28) is a `find`. −6.  
- `first_argument_type` (conditions.wap:84-88) is `value_type(first_argument(tested))` (:128). −4.  
- `parameter_written` (scope.wap:264-267) is `substituted`; the folds at :251, :375, :399 become one  
  `substituted(n, map)` that keeps facts. −3.  
- variables.wap:100 copies the Set half of `globals_named` (:148); `named_variable` (:15-16) and `globals_named`  
  each read `Key(name, Op.Colon, kind)`. −3.  
- `makes_record` (effects.wap:343-346) finds records by name where the binding says `DefinitionKind.Record`. −3,  
  probe first.  
- `is_made`/`made_operation`/`made_written` (effects.wap:321-323) and `is_whole`/`whole_written` (:340-341) split  
  Prim out first: one match each. −2.  
- **Net**: core −45, emit −1. **Tests**: effects, loops, binding, matching, theory_measures, theory_nested,  
  optional_page, subtype, global_write. **Size**: small, a commit per bullet.  

Already one path, left: effects trusts the typer's chosen instance; the argument that shrinks is computed in  
recursion.wap alone; `block_scope` calls variables.wap's `defined_in`; `groups_of` is the one cycle finder.  

### C61. Holes, inductives, dispatch and the machinery: small shrinks  
- Walks that are `nodes_in(n).filter(…)` (core/stage.wap:94): `primitives_in` (emit/emitter.wap:88-91),  
  `hole_nodes` (rules/patterns.wap:173-176), `standard_named` (pipeline.wap:219). −6; measure `primitives_in`.  
- `holes_in` (analyze/holes.wap:161-167) and `names_binder` (:176-180) walk a term where  
  kernel/terms.wap:205 `free_variables` gives each free variable once. −9.  
- A map of lists appended under a key is written at rules/declared.wap:25-32, analyze/calls.wap:634-635,  
  language.wap:18 (`continued`) and :100-101, stage.wap:381, effects.wap:108, kernel/typing.wap:26,  
  kernel/environment.wap:370, prove/linear.wap:105: types words `grouped(items, key_of)` and  
  `added_under(m, key, items)`. core −7, types +4.  
- A case's found letters are worked out at bind from the scope (scope.wap:135-138), again from facts (the  
  `scope == ø` branch of `is_found_name`, inductives.wap:94, behind `case_letters` at fits.wap:152,  
  letters.wap:204, inductives.wap:70) and kept in `TYPES.found` (inductives.wap:200): bind writes them as a fact  
  on the case's name. −5 to −8, medium risk. Tests: proposition_page, enum_page, letters.  
- `s.dispatchers` and `s.lambdas` (types.wap:90-92) hold Defines `s.defines` holds; `dispatcher_retyped` updates  
  both (dispatch.wap:203-204): lists of keys. −2; ends bug 23.  
- `declaration_of(s) != ø and …declaration_name(declaration_of(s)!)` five times (declarations.wap:69, :195;  
  extensions/wasm/modules.wap:159, :185, :256): `declared_name_of(statement)`; `defining_statement` asks  
  `same_place` as compiler.wap:112 does. core −1, extensions −2.  
- `binders_opened`/`Opening` (inductives.wap) is S48's fourth copy. Stay: holes.wap:239's trailing `instance` (typing refuses a function giving a LawInstance when only  
  its loop's return gives one) and CaseTyped `result`, `result_open` (read by `is_open`, inductives.wap:236, :242).  
  −8.  
- For C6: "cannot tell which … it means" at fits.wap:150 and inductives.wap:303. For S40: `is_value`  
  (declarations.wap:193, rules/lowering.wap:114), `continued` (language.wap:18, rules/lines.wap).  
- **Net**: core −40, types +4, extensions −2. **Tests**: theory_elaborate, theory_overloads, rules, typed_rules,  
  overloading, dynamic, lambda_page, modules, hello. **Size**: small, a commit per bullet.  

Already one path, left: enum, class and structure enter the kernel by `record_cases`; a dispatcher's order is the  
call's ranked candidates (C18); `Signature` is the record every stage after declare reads. The stage list at the  
head of compiler.wap:14 says declare reads operated code where pipeline.wap:88 declares shaped code;  
declarations.wap:6-7 names `declares`/`declarations` facts nothing writes.  

### C63. Typer small shrinks  
- `walked_keeping` calls `given_held(given, kept, x)` three times (statements.wap:180, :188, :192) and makes three  
  fresh `ROUNDS_BINDER` locals (:190, :200, :228). −3 with S28; probe that one Local may stand in two abstractions.  
- `is_hole` (rules/patterns.wap:76) is `is_hole_word`, written by  
  hand at shapes.wap:89, :140; shapes.wap:112 is `holes_in`. −2.  
- A source place is spelled four ways (shapes.wap:114, :172; emit/emitter.wap:304 `place_of_code`; errors.wap:84  
  and `declaration_place`): `place_text` in stage.wap. −1.  
- For S40, one name with two meanings: `type_held` (fits.wap:89, declarations.wap:231), `item_type`  
  (recursion.wap:264, type_notation.wap:550), `walked`, `valued`, `ended`, `chosen`, `kept`, `held_keys`,  
  `checked_cast`, `shape_taken`, `case_bound`, `parameter_type` (calls.wap:936, erasure.wap:31, functions.wap:94).  
- **Net**: core −20. **Tests**: enum_page, proof_page, letters, binding, theory_statements, pattern_matching_page,  
  errors, hello. **Size**: small, a commit per bullet.  

### C64. The kernel's bool and Equal theorems are laws in wap/types  
- **Now**: kernel/logic.wap:40-86 builds `false_elim`, `no_is_not_yes`, `yes_is_not_no`, `bool_cases` and  
  `negated` as terms by hand; kernel/equality.wap:97-137 `equal_symmetric`, `equal_transitive`, `equal_congruent`  
  (constants :14-16, `motive_of` :64). `·negated` is the types module's `not` (types/prelude.wap:168). B28 covers  
  the families alone.  
- **Becomes**: laws with proofs by match in types/equality.wap and types/questions.wap, entered as every law is; the  
  provers name them as now.  
- **Net**: kernel −90, types +25. **Needs**: C38 (kernel/counting.wap:174, :240, :286 use three of them at  
  set-up), B28, B6; a proof by match on an Equal proof (a dependent match on an indexed family), which no test or  
  wiki line shows; the interviewer. **Tests**: theory_logic, theory_arithmetic, theory_quotients_wanted.  
  **Size**: big.  

### C65. Library words core names: small moves  
- The uncaught raise names WASI: `RAISING_CALLS = ["fd_write", "proc_exit"]` (core/emit/host.wap), an iovec written  
  in bytecode (extensions/native/memory.wap) that `write_failed` (types/texts.wap) writes in wap, and `STDERR`,  
  `RAISED_STATUS`, `IOVEC_ADDRESS`, `WRITTEN_ADDRESS` (host.wap) beside types/host.wap and types/texts.wap: the  
  emitter calls one types word, as it calls `write`. **Blocked** by B27 and S54. Tests: raise, errors, native, hello.  
- `Range` leaves `CORE_WORDS` (core/type_notation.wap; one reader, analyze/data.wap), with a seed refresh (the ids  
  after it move). **Blocked** by C4. Tests: ranges, range_page.  
- `embedded("file")`: C66.  
- `is_plain` (analyze/fits.wap) lists four type names beside `BOXED_WORDS` (kernel/primitives.wap). 0; **blocked** by  
  bug 27.  
- `EQUAL_CHAIN_WORD` (core/stage.wap) belongs with its siblings in types/questions.wap. **Blocked** by the seed rule:  
  the word enters types/questions.wap first, and core reads it from there after the seed refresh that carries it  
  (stage.wap's TODO). The same road serves B23's `MISSING_WORD`, `NOT_WORD`, `TRUTHY`, `SET_WORD`, `GETTER_WORD`,  
  `PLUS`, `SLICE`, `RAISE_WORD`.  
- `INIT_EXPORT` (core/emit/functions.wap) and `TABLE_EXPORT` (kernel/opcodes.wap) written again in  
  extensions/native/run.wap.  
- **Size**: small, a commit per bullet, each once its blocker is gone.  

### C66. `embedded` is a library word with a wiki section  
- **Now**: `embedded("file")` is known by name in lowering (core/rules/lowering.wap:47, :78, :99-100) and defined  
  nowhere; test/test_texts.wap:27 cites wiki/text.md "Embedded files", a section the page lacks.  
- **Becomes**: the wiki section (`embedded("logo.svg")` is the file's text, read at compile time) and  
  `embedded(path: text): text := prim embedded(path)` in the library, the emitter reading the file beside the  
  source.  
- **Then** (the TODOs in the source): `RULES_FILE` in core/pipeline.wap becomes `embedded ./types/rules.wap`;  
  `LAWS_SECTION`'s data is `embedded wap.laws` where it is used, and core/sections.wap goes whole.  
- **Net**: core −4 and core/sections.wap, types +2. **Tests**: texts, rules, laws_page, hello. **Size**: small.  

### C67. Every currency symbol is read one way  
- **Now**: the reader makes `€` a name character and `₹` an operator glyph (core/parse/atoms.wap:28-32, :244).  
- **Becomes**: one rule for every symbol of Unicode's currency category (Sc), the reading the wiki implies; no  
  list of glyphs in core.  
- **Net**: core −2. **Tests**: reader, the wiki page naming currency. **Size**: small.  

The language's own names in core, left: the operators and keywords of the syntax; the annotation words core asks  
by role; the type notation's core words (C30); the Node shapes; fact names (B18) and generated names; the wasm  
format; the question and effect words imported from the types module; the kernel's axioms and refusal texts.  

Already one path, left: groups.wap's walk; `head_identified` beside `written_identified` (they differ on a call's  
head); the typer's state (41 fields, each read); emit/memory.wap's layout.  

## Library (read once; outside the core focus)  

- **L1. One scanner in lib/text.wap.** `Cursor` (lib/text.wap, used by json and toml) and `Scan` do one job;  
  lib/xml.wap:14, :26-45 and lib/regex.wap:47-56 each keep a `Reader`; lib/ini.wap:23, toml.wap:15, yaml.wap:26  
  each define a "line N: why" raiser. One `Scanner` with `fail(message)` by line and column. lib −55. Tests: xml,  
  regex, json. Small to big.  
- **L2. Small copies.** The hex digit table in lib/text.wap:169, xml.wap:17, html.wap:43, url.wap:9 beside  
  math.wap:108 `BASE_DIGITS`; the escape table in html.wap:6 and markdown.wap:15; `vec_add`, `vec_sub`, `vec_scale`  
  (lib/geometry.wap:10-13) are `.+`, `.-`, `.*`, and lib/clustering.wap:153-155 has them again; `as_number`  
  (sorted.wap:10) and `number_of` (json_tools.wap:25); `min_count` (sound.wap:1151) is `min`; `indent_of`  
  (markdown.wap:22) and `leading_spaces` (yaml.wap:17); `is_digit_text` (markdown.wap:29) is `is_digit`;  
  `capitalized` in slugs.wap:57 and sound.wap:579; `sapply`, `lapply`, `vapply` in lib/R.wap one body. lib −35.  
  Small, one commit per file pair.  

## Native driver and tests (read once; outside the core focus)  

- **N1. The driver's subcommands are rows.** `commands()` (extensions/native/commands.wap:25-47) is a table, yet  
  `format check`, `format rules`, `fix check`, `apply check` are worked out by hand in driver.wap:315, :215-219,  
  :198-199, :224-225, with one refusal written three times (:182, :202, :227) and "no .wap file" three times; the  
  `Action` enum and the 16-line `ran` match (driver.wap:436-451) map rows to functions a row could hold. −35.  
- **N2. The tools run in process.** verify, check, usage, fix and format each start a wap process by a hand-quoted  
  shell string (driver.wap:126, :262, :188, :213, :344), `wap fix <folder>` one more per file; one  
  `tool_ran(part, words, output)` over `module_ran`. "Run into a temporary file and read it back" five times  
  (:163-169, :346-352, :240-245, :331-336, :258-271). −27, and faster.  
- **N3. Cached modules and host reads once.** "Read a cached module, else compile and keep" in programs.wap:22-28  
  and compiler.wap:38-43; `host_block(8)` then `file_read` six times; the compiler module read and hashed twice on a  
  miss; copies in run.wap and linking.wap (export names twice, the imports walked four times, `PATH_BYTES` twice);  
  host wrappers types/system.wap already has (`file_read`, `written`, `byte`, `getenv("HOME")`). −44.  
- **N5. warp left in the driver.** `is_program_file` takes `.warp` names (driver.wap:110-112); comments cite warp's  
  files (commands.wap:2, :22, :90; driver.wap:452; editing.wap:1; run.wap:32; c.wap:77); orphan comments at  
  driver.wap:35, :44-46, :53-54, :58-59. −12.  
- **T1. Checks written twice.** Of 6,463 distinct lines in 406 test files about 30 check lines are copies:  
  test/test_conversion.wap:5-11 (in test_numbers.wap:40-48), test_data.wap:29-31 (test_lists.wap:13-15),  
  test_units.wap:11-12 (test_unit_page.wap), test_variants.wap:39, four of test_pga.wap's (test_pga_page.wap);  
  test/wap/test_effects_refusals_wanted.wap:17-21 and test_theory_elaborate_wanted.wap:19-21 copy green lines. A  
  test line goes only with the user's word.  
- **T2. Scripted checks that print a plain value.** About 137 of the 342 `check(… ran("…"))` lines under test/wap/  
  expect a printed value and no refusal; in the plain file of the same name they cost no compile each. A faster  
  suite, 0 lines; big.  

## Leave alone  

- The reader, the operator table and the rule engine's matcher and templates: one of each, small.  
- The kernel's rules (terms, levels, compute, equal, typing, inductive, recursors, nested, quotients).  
- Course-of-values recursion beside measured recursion (S28).  
- `and`/`or` as rules (S34). The Lean export beside `show`: two outputs, two walks.  
- test/wap/test_hello.sh as a script of its own: it runs before a wap exists.  

## Bugs to probe (met while reading; none confirmed by a run)  

Owner: wap-worker probes 1, 5, 6, 9, 12, 13, 19, 23 and 27; the others are open.  

2. `Trial` (core/analyze/calls.wap:709) restores neither `deferred`, `dispatchers`, `boxed`, `lambdas` nor  
   `unknowns`: a failed trial may leave a dispatcher or a deferred call behind. Fixed by S32.  
4. `Found` (core/analyze/holes.wap:187) keeps neither `el.holes` nor the checker's levels: every level hole made in  
   a trial that is taken back stays; the provers try once per law per goal.  
6. `wap format` writes a raw ESC or NUL into the file for `\e`, `\0` (types/texts.wap:417 `escaped`). Fixed by S12.  
7. The unifier lacks three of the kernel's equality rules (`proofs_equal`, `literal_opened`, `structure_eta`); only  
   closed terms fall back to the kernel (core/analyze/unify.wap:26), so an open numeral against its successor form,  
   two proofs of one proposition, or a structure against its fields may fail to unify.  
9. extensions/native/programs.wap:52-66 keys a compiled program's cache by following quoted `use "…"` and  
   `include "…"` lines only: after an edit of a module used as `use math`, `wap prog.wap` may run the stale module.  
10. extensions/c/functions.wap writes a `warp.c_functions` section the native wap never reads (about 25 lines); only  
    the playground's host script may. Remove once that is checked.  
12. An enum case's tag is an index over every enum (core/emit/patterns.wap:170-173): a case made in a compiled  
    module and matched in the program that uses it may get two numbers.  
13. `x.f` without parentheses enters at `call_chosen` (core/analyze/calls.wap:341) and skips `own_words`: `p.show`  
    and `show(p)` may choose two definitions. A function value's instances made for an overload that loses stay in  
    `s.functions` (`taken_back` rewinds holes only).  
14. `is_equality` (kernel/inductive.wap:268) catches every error without `refusal_only`: a fault in the trusted code  
    reads as "no equality"; core/analyze/inductives.wap:224 `equality_bound` does the same. It also rebuilds Equal's  
    terms at every `equation_of`.  
15. `field_of` (kernel/compute.wap:134-140) computes outside `deeper`: a deep chain of projections may overflow the  
    stack where iota says "gave up".  
17. A block comment alone on a deeper line may open an empty block (core/parse/layout.wap:133 skips no `/*`).  
18. `declared_rewritten` (core/rules/declared.wap:23) repeats while names grow, with no round limit.  
20. A structural recursion that gets no course drops `course_of`'s reason and falls to the measured reading, or is  
    reported Div, without saying why.  
21. A lowercase letter works in a parameter's condition (scope.wap:409) and not as a value letter (:188, :437).  
22. `"·below"` is three constants of three meanings (kernel/counting.wap:48, courses.wap:23, recursion.wap:33);  
    recursion.wap:139, :144, :191 write `"below"`, courses' `BELOW_VALUE`.  
23. shapes.wap:55 writes the shaped Define to `s.defines[key]`; types.wap:276 places the copies in `s.lambdas` and  
    `s.dispatchers`: a shaped lambda or dispatcher may be placed unshaped.  
24. inductives.wap:243 raises plainly inside the `try`: a case giving another enum's type stops the compile where  
    the kernel's own refusal (kernel/inductive.wap:162) leaves the enum assumed.  
26. recursion.wap:259's `item_type` takes the one argument of any type: a family of one index, `Even(n)`, may be  
    read as a list of `n` in a measured recursion.  
27. `is_plain` (core/analyze/fits.wap:359) misses i32, i64 and float32, which `BOXED_WORDS` holds: probe  
    `x: any = i32(5)`.  
28. `UNBUILT_SCOPES = ["package", "project"]` (core/analyze/declarations.wap:47, :90) refuses a form as unbuilt.  
29. `T??` builds its Error as the bare word (core/type_notation.wap:397) where `is_error` (dispatch.wap:337) wants  
    the Node case: `error_part` may not find the Error in an `int??`.  
8. nodes.wap `code()` prints `2.0` as "2" where format.wap:34 adds ".0": an error quoting code shows another  
   literal. format.wap:144 `is_word` tests `is_alpha` where the reader tests `is_glyph`.  
