# One-type-world: the type walks outside otw-done.md's (a) table

Read on main 52abe4ef4: core/analyze letters, fits, conditions, matching and dispatch. Each item below answers a type
question ("do these types fit", "is this that type", "what does this letter bind to") by a walk of its own and is no
item of notes/audit/otw-done.md's (a) table. Criterion (2) of that file wants each to become a kernel call, or to be
named as a question the kernel has no types for (and so a (b) conversion by its own right).

## Answerable by the kernel now

| file:line | item | question it asks | kernel call that answers it |
|---|---|---|---|
| fits.wap:374–381 | `bare_fit` | is the given type of the bare kind wanted (`list`, `map`, `function`, an any-instance), or an enum | `unified(wanted applied to fresh holes, given)` under `taken_back`; the enum arm is a record lookup, not a walk |
| letters.wap:171–244 | `lettered`, `under`, `opened`, `letters_found`, `found_letters`, `level_names`, `levels_bound`, `parameter_letter`, `own_domain` (~33 lines) | a definition's letters as binders and its parameter types under them: what each letter is, before a call binds it | the kernel's own telescope: the signature as a Π over its letters, instantiated with implicit holes (`instantiated_all`, which `letter_holes` uses already). Not in the (a) table though `letter_holes` and `parameters_holed`, which read them, are: unowned, goes with r1-one-unifier step 3 (int-split's letters 2c works on `opened`) |
| letters.wap:28 | `takes_any_item` | does a bare `list` / `enum` parameter take any item type | the bare-kind unification of `bare_fit` above |
| matching.wap:87, 94 | `pattern_typed`, the check that a pattern's value can be the subject's | is the pattern's type the subject's (`!=`, else `one_family`) | `unified(value_type(pattern), subject)`, a family's indices by `equal` as `same_family_member` does |
| dispatch.wap:187–190 | `taken` (with `fits_generic` 219–222 on top of it) | which boxed types a generic parameter's letters bind to | `unified(parameters_holed(definition)#at, type)` under `taken_back`, as `binds` does through `bound_into` now; its `bare_fit` arm as above |
| dispatch.wap:77, 84 | `counted_for`'s own-type test, `refined_at` | is the argument's type the parameter's, by term identity | `equal`; identity is its fast path, so this is the call it already makes in all but name |

## Criterion 2 question for the user: subtyping walks

Neither (a) nor (b) until the user decides: a kernel subtyping judgment makes them kernel calls, or subtyping declared a conversion makes them (b).

| file:line | item | question | why no kernel call |
|---|---|---|---|
| fits.wap:196–259 | `conversion`, its Same arms | is a value of the given type, as it is, one of the wanted type: an alias word as its base, a class as one it extends, a shape as its parent, a list or an optional by its parts (covariance), a union's parts | subtyping: the kernel has equal and the unifier, no subtype judgment; the two-universes arm already leaves a level with a parameter to the kernel's entry check, and the kernel_equal arm is a kernel call |
| fits.wap:67–79 | `parts_as_they_are`, `held_as_it_is` | is a `list<Record>` a `list<Node>`, a `list<text>` a `list<text?>`, part by part | covariance, subtyping again; equal refuses both |
| conditions.wap:173, 200 | `type_test_typed`, the arms that answer `x is T` while compiling | can a value of this type be of the tested type (or of its parent), by any conversion | asks `conversion`, whose Same arms are subtyping and whose other ways (Checked, Read, Boxed) are code; equal would make `x is char` of an any a compile-time no |

## Questions the kernel has no types for (stay, as (b) by their own right)

| file:line | item | question | why no kernel call |
|---|---|---|---|
| fits.wap:400 | `boxed_fit` | does every type passing as the given one pass as the wanted one (any, number, unions) | unions, any and number are no kernel types (as `joined_type`, `wider` in (b)) |
| fits.wap:387–391 | `extends_class` | is a class's value one of a class it extends, up the chain | `extends` has no kernel form; it becomes a kernel call only once extension is a declared coercion or subtype in the kernel's environment |
| fits.wap:394–397 | `narrowed_part` | which part of a union or optional a value narrows to | union parts, and it picks a narrowing call (code) |
| dispatch.wap:311, 314 | `takes_held`, `tested_fit` | does a place take a value as held / does a run test choose it | answered by `conversion` and unions: dispatch code (b) |

## Already named in otw-done.md as mixed (b), listed for completeness

- letters.wap:249–276 `bound_into`, 283–304 `bound_as`: the part-by-part walk kept for the conversions it carries into
  nested letters; their hole and universe arms call `unified`.
- letters.wap:315–326 `read_type`, `reads_as`: reads, conversions.

## Outside the five files

- calls.wap:674 `type_converts` (with `converts_into` 669): the same Same arms over again for overload choice. Not in the
  audited files, but criterion (2) asks the same of it.
