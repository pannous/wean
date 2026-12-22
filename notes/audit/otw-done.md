# One-type-world: what "done" can mean for the five script-typer files

The five files read on main 37729ebeb (core/analyze letters, fits, conditions, matching, dispatch: 1,667 lines).
Each top-level item (function, constant, class, with the comments above it) is in one of two classes:

- **(a) goes**: a typing question the kernel answers already or could answer: what a call's letters bind to, a
  type with its letters filled, whether two types are one, whether a case's value has its family's type, whether a
  match covers an enum, whether an obligation is proved.
- **(b) stays**: a conversion or a code choice: how a value gets where another type is wanted (box, read, wrap,
  narrow, check, adapt), which instance a call is typed and emitted as, the run-time dispatch over an any, the
  findings of a test that change how a variable is held, the typing of an If's or a Case's code.

## Counts

| file | source lines, comments included | (a) goes | (b) stays |
|---|---:|---:|---:|
| letters | 375 | 210 | 165 |
| fits | 403 | 94 | 309 |
| conditions | 220 | 16 | 204 |
| matching | 261 | 50 | 211 |
| dispatch | 408 | 61 | 347 |
| **total** | **1,667** | **431** | **1,236** |

## (a) by owning step

| source lines, comments included | step | items |
|---:|---|---|
| 210 | r1-one-unifier step 3 | letters: letters_bound, letter_holes, level_letters, called_as, letter_named, named_letters, parameters_holed, type_substituted, substituted, function_value_bound, written_parameters, the settling of unknowns (settles, settled_if, settled_since, letters_settled, unknown_settled, unknown_kept, settled_type), answered_now, itself_bound, binds and the small predicates (has_letters, has_unknowns, has_letter_holes, letters_in, holds_type) |
| 90 | **none: a new step, case-calls-on-pi** | fits: holder_of, holder_made, holder_bound, case_made, case_signature, case_kernel, case_bound, case_found, field_type_in, letters_filled, field_wanted, names_found, names_parameter, opened_letters, field_type; matching: subject_holder, case_pattern_typed, case_in_enum_typed |
| 51 | OTW 4 one-discharge-channel | dispatch: Obligation, obligations, proved_lines, proved_met, OBLIGATION_LEFT, obliged; conditions: subset_found, holds_parent, is_variable |
| 29 | OTW 7 match-on-kernel-cases | matching: unmatched, cases_missing, case_opened, wildcards (the enum columns) |
| 26 | OTW 5 run-check-by-obligation | dispatch: settling, settling_lines, settled_node, lone_narrowing, NARROWED, SETTLED_AS, LINES_JOINED |
| 15 | r1-one-unifier step 3 (already kernel calls) | fits: kernel_equal, same_family_member, one_family |
| 10 | **none: a new step, rule-hole-fit** | fits: fits_type, held_fits, type_held |

The two unowned groups:
- **case-calls-on-pi** (90 source lines): a case call, and a case pattern, are typed by hand: the holder's letters are
  filled from the given values, a family member's indices bound or taken from the type wanted. The kernel has each
  case's constructor Π already (case_kernel reads it), so a case call can be the application of that Π with its
  record's parameters as implicit arguments, typed by the one unifier. OTW 6 records-typed-words, parked, was about
  Fill and record words, not about these calls.
- **rule-hole-fit** (10 source lines): whether a typed rule's hole takes a node's type is a hand walk (a bare generic word
  takes any parts, a subtype fits where its parent does): unified against the hole's type with fresh holes for its
  letters.

## Mixed items counted as (b)

These stay, though each holds typing arms:
- dispatch `counted_for`'s `own`: its `==` is a fast path only; a pair the kernel holds equal
  but `==` misses falls to `type_converts`, whose conversion ends in kernel_equal, so the choice is the same.
  `refined_at` asks the kernel (kernel_equal) where `==` differs, as a type written another way may be the refinement
  itself. dispatch `taken` and `fits_generic` ask only through bare_fit (a kernel unify) and binds.
- dispatch `deeper_type`: the dispatcher's termination guard, refusing a round that boxes a type holding one an
  earlier round boxed (`list<list<T>>` after `list<T>`); a code choice, asking the kernel nothing. Its subterm test
  is the unifier's occurs check.
- fits `conversion` (67 source lines): its Same arms (equal, bare kind, class extension, subtype base, two universes, a
  shape's parent, kernel_equal) answer "is this type that one", about 20 source lines; the `STATEMENT_TERM` arm (2 source lines)
  is OTW 1's. The rest chooses Boxed, Read, Wrapped, Narrowed, Settled, Held, Adapted or Checked, which drive
  code.
- letters `bound_into` and `bound_as` (53 source lines): the step-3 finding (notes/simplify-plan.md B5) keeps their
  part-by-part walk because it carries the conversions into nested letters; their hole and universe arms already
  call `unified`.
- conditions `if_typed` and `condition_typed`: the `is_prop` refusals are OTW 2's answer (landed); what is left
  there are the refusals themselves.

## Criterion 2 question for the user: subtyping walks

Counted neither (a) nor (b): fits `conversion`'s Same arms, `parts_as_they_are`, `held_as_it_is` and conditions
`type_test_typed` (notes/audit/otw-walks.md) ask whether one type is another's subtype (an alias as its base, a class
as one it extends, a shape as its parent, lists and optionals by their parts). The kernel has equal and the unifier, no
subtype judgment, so criterion (2) holds for them only with a kernel subtyping judgment, or with subtyping declared a
conversion and so (b).

Letters `bound_into` is the unifier's answer over `adapted`'s conversions now: what a letter binds to is the kernel's,
the conversions stay (b).

## What (b) is

- **fits** (309): the conversions and their code (conversion, converted, repacked, boxed, at_tails,
  narrowing_converted, as_wanted), and the join of two types into a union, an optional or any (joined_type, wider,
  parts_type), which the kernel has no types for.
- **letters** (165): instances: deferred calls, settling unknown item types to any, one instance per settled set of
  argument types (all_settled, distinct_instances, settled_everywhere, facts_settled), a function value typed for
  the wanted parameters (value_function_typed), and bound_into or bound_as above.
- **conditions** (204): a test's findings that change how a variable is held (present, of a type, flipped), the
  truthiness of a value, `x is T` chosen at compile time or tested at run time, a read back.
- **matching** (211): typing an arm and its pattern (bindings, casts for fields of a letter's type, declared shapes,
  list patterns, patterns by inverse), the raising arm, the witness for lists and shapes, the refusal text.
- **dispatch** (347): run-time dispatch over an any: the ranked chain of `is` tests, the generic choices for
  boxed types and their rounds, field reads on an any, exported dispatchers, the narrowing and unfailed functions,
  condition functions.

## The done criterion, sharpened

"The five files are deleted or folded into the kernel's path" cannot be met: 1,236 of their 1,667 lines (74%) are
conversion and code choice, which the kernel does not decide. A criterion that can be met:

1. The 431 (a) source lines (comments included) go: 210 to r1-one-unifier step 3, 51 to OTW 4, 29 to OTW 7, 26 to OTW 5, 15 folded with step 3,
   and two new steps, case-calls-on-pi (90) and rule-hole-fit (10).
2. Nothing left in the files asks a typing question itself: every "do these types fit", "what does this letter bind
   to", "is this proved" is a call of the kernel (unified, equal, a proved obligation), never a walk of its own.
3. The (b) lines stay, under names that say what they are (conversions, instances, dispatch, findings, patterns)
   rather than as a script typer.

## Left

(a) left at 97cfce945: 0 definition lines (none); definition lines, the comments above them not counted (the 431 above counts them); an item still defined whose question is a kernel call now, or asks none, is done.

| step | owner | branch | items left | definition lines |
|---|---|---|---|---:|
| r1 step 3 settling | wap-worker-5 | otw-letters-settling (after int-split's otw-bound-unify) | none: done | 0 |
| r1 step 3 letters | wap-fable-match | letters-as-binders | none: done | 0 |
| r1 step 3 predicates | wap-worker-5 | otw-letters-settling (bdb0763c4) | none: done | 0 |
| r1 step 3 occurs | wap-fable-match | kernel-occurs | none: done | 0 |
| r1 step 3 kernel calls | wap-fable-match | one-family-kernel | none: done | 0 |
| case-calls-on-pi | wap-int-split | otw-holder-unify | none: done | 0 |
| OTW 4 one-discharge-channel | wap-t4e-port | subset-by-kernel | none: done | 0 |
| OTW 7 match-on-kernel-cases | wap-fable-match | otw7-kernel-coverage | none: done | 0 |
| OTW 5 run-check-by-obligation | wap-miner | run-check-by-obligation | none: done | 0 |
| rule-hole-fit | wap-fable-match | rule-hole-fit | none: done | 0 |
| letters by position | wap-int-split | (none yet) | none: done | 0 |

Still defined, done in place:
- kernel_equal: already a kernel call (otw-done)
- same_family_member: already a kernel call (otw-done)
- has_unknowns: a cached flag of the term
- letter_holes: kernel holes over instantiated_all (letters-kernel 9ebeee935)
- parameters_holed: the kernel's opening of the binders
- level_letters: the kernel's level holes
- called_as: filled
- answered_now: the unifier's answered
- itself_bound: answered_now
- named_letters: which parameters are letters, read from the declaration: no type question
- settled_if: the unifier's trail (kept_if)
- settled_since: the unifier's trail
- case_kernel: the constructor's Π (case-calls-on-pi)
- case_made: the constructor's Π where the kernel declares the enum
- case_signature: case_made
- holder_made: case_made and holder_bound
- field_type: reads the written type: no type question
- case_pattern_typed: subject_holder's question
- case_in_enum_typed: subject_holder's question
- settling: a fact on the call: no type question (run-check-by-obligation 957b298d4)
- settling_lines: a fact on the call
- settled_node: a fact on the call
- NARROWED: a fact name
- SETTLED_AS: a fact name
- LINES_JOINED: a constant
- unmatched: its enum column is cases_missing's; lists, declared patterns and shapes keep their walks as (b) (otw7-kernel-coverage 7ab4cb093)
- cases_missing: split by the kernel's cases, a row reaching a case by its constructor id (7ab4cb093)
- case_opened: builds patterns: no type question
- wildcards: builds patterns: no type question
- Obligation: carried into the kernel; an obligation closes by unifying with a proved theorem (one-discharge-channel 862f5967c)
- obligations: Obligation's list
- OBLIGATION_LEFT: a warning text
- obliged: records an Obligation: the question is the kernel's discharge
- letter_named: done (supervisor's audit of letters-calls 63f3b9b3e)
- written_parameters: done (supervisor's audit of letters-calls 63f3b9b3e)
- held_fits: the kernel's unify (letters_unified, rule-hole-fit 9c7603376); its narrowed_type step is the criterion 2 subtyping question
- fits_type: held_fits
- type_held: reads the facts: no type question
- one_family: the kernel's unify of the given type with the family's head (one-family-kernel 66e1068c9)
- letters_in: the kernel's constants_in (otw-letters-settling c0fa980d4)
- has_letter_holes: the kernel's free_variables (c0fa980d4)
- has_letters: a cached flag of the term and letters_in
- letters_bound: each binding is bound_into's: bound_into is the unifier's answer over adapted's conversions (otw-bound-unify 9dba68882)
- function_value_bound: bound_into's
- binds: bound_into's
- settles: bound_into's
- letters_settled: letters_bound's
- unknown_settled: bound_into's
- case_bound: letters_bound's
- field_type_in: the constructor's Π (case_kernel) (otw6-class-pi a75e8d365)
- field_wanted: the constructor's Π (declared_constructor) (otw6-class-pi a75e8d365)
- opened_letters: the kernel's binders_opened
- holder_of: builds the record's type from given letters or fresh unknowns: no type question
- holder_bound: the unifier settles the member against the one wanted (otw-holder-unify c95b0f20c); the head test only guards the call
- subject_holder: holder_bound's
- letters_filled: unifies the holder with the record's head over a hole per letter, then filled (otw-letters-filled 2f199743c)
- subset_found: the condition's statement unified with the subtype's condition over a hole for it, the subject's type checked by equal (subset-by-kernel 7b83b28a5)
- is_variable: a symbol with a definition: no type question

Unclear, not counted above:
- unknown_kept (13 definition lines): filled and answer_kept, but also functions_joined and adapted_name (supervisor audit)
- lone_narrowing (7 definition lines): asks conversion's Narrowed, a conversion (supervisor audit)
## Closing audit at 97cfce945

- Criterion (1): 0 (a) definition lines left; every item of the (a) table is gone or a kernel call (the table above).
  The five files hold 1,733 source lines (letters 398, fits 440, conditions 221, matching 268, dispatch 406), all (b)
  or done in place.
- Criterion (2), notes/audit/otw-walks.md re-read item by item: `bare_fit` unifies a bare kind with the given type
  (fits.wap:413); the letters' binders are the kernel's abstraction and instantiation (`lettered`, `under_letters`,
  `letters_filled`, letters.wap:211–249); `pattern_typed` asks `one_family` (matching.wap:95); `taken` and
  `fits_generic` ask `bare_fit` and `binds` (dispatch.wap:183–218); `refined_at` asks `kernel_equal`
  (dispatch.wap:80). None walks a type of its own.
- No type is filled by node substitution: a case given its enum's parameters, `Equal.refl(nat, 2)`, takes its member
  type by `letters_given`, the kernel's instantiation (types.wap:823); a hypothesis and a law's statement at a call are
  the kernel's instantiation of the parameters' variables (`statement_at`, calls.wap:402). stage.wap's `substituted`
  is left to node work asking no type question: patterns built (shapes.wap:126, rules/patterns.wap:304), and a written
  name made its binder's variable before the kernel abstracts it (an index's letters, inductives.wap:166; a universe
  parameter, type_notation.wap:951).
- Still walking, the subtyping question above: `conversion`'s Same arms (fits.wap:239, 252, 256, 259, 282),
  `parts_as_they_are` and `held_as_it_is` (fits.wap:69–80), `extends_class` (fits.wap:424–428), `type_test_typed`
  (conditions.wap:172, 197, 199) and, outside the five files, `type_converts` (calls.wap:713).
- Unclear since the supervisor's audit, counted neither way: `unknown_kept`, `lone_narrowing` (conversions they ask).
