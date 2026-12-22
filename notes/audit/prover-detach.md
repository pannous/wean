# The prover beside core  

Core types a program and forms only the kernel terms a type reads. The terms of function bodies and everything that  
proves are the prover's, wap/prove, which core reaches through one seam, the term maker  
(core/analyze/types.wap TermMaker). A build loads none and pays for none.  

## The seam  

Each part is ø until the prover loads them all (prove/bodies.wap terms_made).  

| part | core asks it at | the prover's | with none |  
| --- | --- | --- | --- |  
| writes | terms.wap termed, each node typed under Γ | body_termed | the node holds no term |  
| reads | terms.wap term_of | written_read, which counts the meters | the term typing wrote, else one formed from the node (form_term) |  
| forms | types.wap body_form, a form only a body or a proof has | body_read | no term |  
| defines | terms.wap definition_of | body_defined: statements, matches, recursion | the one value the function is (value_closed) |  
| closes | types.wap function_closed | define_closed | the Define as typed |  
| judges | types.wap typing_judged | typing_settled: theorems, conditions, obligations, the program's own functions | the obligations alone |  
| proves | terms.wap condition_proved | obligation_proof | no proof |  
| meets | terms.wap obligation_entered | open_met | not met: the check stays for the run |  
| ends | effects.wap loop_ended | loop_ends | not proved: the loop may run forever |  

A part is a field holding a function, never a function handed along as an argument: a function of the prover's own  
call cycle cannot be given as a value from inside that cycle, where its instance is not typed to its end.  

## Three ways to run  

- A build loads no term maker: a term is formed only where typing reads one, a closed obligation is computed, nothing  
  is proved. A function is defined there where its body is one value and known by its type alone otherwise; a fit  
  refused over types naming such a function says so and names `wap verify` (fits.wap unread_said).  
- The census loads it without proving (TYPES.judged_all): every node of wap's source and of the term maker's own  
  files holds its term, so the meters read 0 (test/wap/ratchet_census.sh, over test/wap/compile.sh compiler_sources).  
- `wap verify` loads it and proves (prove/laws.wap program_typed).  

## What typing owes the term maker  

Every node typed under Γ passes through `termed`: typed_form ends in it, and a node typing builds itself, a test, a  
read or a cast, is termed where it is built (types.wap tested_reads, with_closed_term). A node given a new type drops  
the term it held (types.wap with_type_of), so whoever retypes a typed node terms it anew (calls.wap  
settled_directly). One left out is read without its term only where the code around it is typed after the types that  
read as its own are known, so the meters meet it in some orders of typing and not in others: where a meter rises  
after modules move, look for such a node first.  

A node whose term typing cannot read yet waits, a local in its term's place (prove/waits.wap): a function's are read  
again where it closes, a statement's outside every function where typing ends.  

## The meters of a program  

The census reads the meters over wap's own source. A program's are read through the verify door, which loads the  
term maker: `wap <folder>/verify.wasm --seed <folder> --stage-costs <program>` prints them on stderr. By effect counts  
terms rightly turned down too, a loop's condition calling what acts (`while exited(child) is ø`), so only walked,  
rejected and empty roots name a gap of typing there.  

## What core keeps  

- The term former for values inside types: form_term's value arms, among them a choice on a bool, the `and`, `or`,  
  `not` and `if` of a condition (choice_term), held_term and the fits into and out of subtypes (terms.wap).  
- Enums and classes as the kernel's blocks (inductives.wap): a build computes closed obligations, checks that a match  
  covers its cases and reads families as types, all on the blocks.  
- The products' declarations (type_notation.wap products_declared), which the environment holds before any course.  
- The kernel's counting, equality and logic files: the environment declares them and the value former names them.  
- The effects' refusals, in place, Div and Noncomputable, which run in every build (effects.wap).  
- The doors: `TYPES.prove` for a proof hole (terms.wap proof_by, hole_proved), the laws a proving compile tries  
  (types.wap law_tried) and Γ kept at every loop and lambda (gamma_at).  

## What the prover holds  

prove/bodies.wap makes the parts; waits.wap holds the nodes whose terms wait; statements.wap, matches.wap,  
recursion.wap, courses.wap and loops.wap read a body's term; beside them the provers (prove.wap and the ways to prove).  

The term maker's empty hooks are the defaults declared by `TermMaker`. Resetting the global term maker constructs  
that default value; consumers read the global at each use, and no separate reference to its hook object is kept.  

## Open  

- `wap proved` checks a program with the prover and then builds it without (extensions/native/driver.wap proved_ran):  
  a program whose types need a body a build does not read passes the check and is refused by the build, while  
  `wap verify <file> <out.wasm>` builds it.  
- The laws split (lib/x.wap, laws/x.wap, proofs/x.wap): a build then reads no law.  
- Function values' terms: one adapted to a wanted signature holds its own function's term, which the wanted type  
  turns down, and a named one given to an untyped parameter is read before its value's type is filled (rejected); one  
  an unknown held, an item of a list or an arm of an `if`, is settled after typing wrote its term (walked, empty root).  
- A library function's private cache in a global is no State at the library's word (effects.wap is_memo): a function  
  of a used module that counts into a global only it uses reads as Pure, and a law may state its calls equal.  
