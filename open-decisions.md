# Open decisions  

## Red-test sprint (wap-sprint-a)  

1. A pattern inside a pattern. `match t { node(leaf, r) => … }`: test_theory_elaborate says it computes and falls to the  
   next arm when the inner part differs (green); test_theory_elaborate_wanted says it is refused (red). Choices: keep  
   computing (drop the wanted line) / refuse it. Recommend: keep computing.  
2. A list a function makes and changes itself. `f() := { xs = []; xs.add(1); xs }`: test_effects says Allocation, its  
   line 65 says Pure for a function writing `[]`. Choices: both Pure / both Allocation. Recommend: Pure (nothing outside  
   the call changes).  
3. A block assigning a main-level variable. `n = 0; twice { n += 1 }` is refused today ("this could change the  
   Global"); block.md and signal.md write it without `global`, charged.md §3 asks for `global n` (14 red lines).  
   Choices: no `global` needed / `global` needed. Recommend: no `global` (block.md's reading; charged.md follows).  
4. Tests that use words the language no longer has (≈25 lines, theory files): `bool.yes`, enum cases named `yes`/`no`,  
   `Unit`, `Not`, `Subset.intro`, `int.of_nat`, `pure`, `And`/`Or` without `use logic`, `said_of` where `elaborated`  
   is meant. They fail on the old word, not on what they test. Choices: rewrite each to today's word / drop them.  
   Recommend: rewrite (`yes`, `not`, `as int`, `use logic`, `elaborated`).  
5. Tests expecting a non-canonical spelling (≈15 lines): `nat` for a numeral (numerals are int), `Stack(nat)` for  
   `Stack<nat>`, `'b'` for a one-character text (test_graphs, 5), `true` for yes, `3 m` for `3m`, `list of exact` for  
   `list<…>`, old refusal wordings. wap already gives the canonical form. Choices: expect what wap prints / change wap.  
   Recommend: expect what wap prints.  
6. Tests whose own names collide with a word (≈8 lines): a variable `absent` (an alias of ø, test_truthiness), `i = 0`  
   making the arm `i: int` read two ways (test_switch), enum cases `number`/`show`/`block` (test_type), a program  
   redefining `each`, test_signal watching plain variables where signal.md writes `signal(0)`. Choices: rename in the  
   test / change wap. Recommend: rename in the test.  
7. A plain build asked for what only `wap verify` does (≈5 lines): test_universe_refusals_wanted wants the kernel's  
   `refused by …` from a build (test_theory:14-15 already checks it through verify), test_fast_ints_wanted wants a law  
   checked at run time. Choices: drop as covered / move to verify lines. Recommend: drop the universe pair, move the  
   law line to verify.  
8. Forms no wiki page promises (≈30 lines): Python interop (test_python, 8), the language server (test_lsp, 4),  
   load/wasm_call (test_wasm, 4), stored_save, `{a:1} == (a:1)`, `dict.fromkeys`, `email optional`, `0 and "hi"`,  
   `yes ≈ 2`, `twice "ab"`. Choices: drop them / write the wiki pages. Recommend: drop the edge ones (`0 and "hi"`,  
   `yes ≈ 2`, `twice "ab"`, `email optional`); Python, language server and wasm loading get a wiki page each if wanted.  
  
- Kernel soundness in Lean (card lean-soundness): start a cloud fleet on the free API tokens? Lean proofs of the four  
  departures from Lean 4's kernel rules, then that the checker obeys the rules; Lean files only, no core change.  
  Choices: cloud fleet / Grok / later. Recommend: cloud fleet.  
