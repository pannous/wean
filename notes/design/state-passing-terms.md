# State-passing terms: a proposal for the user

## The question

A function whose only effect is **State** (it writes into a value it was given: `xs.add(x)`, `c.n += 1`) has no
kernel term today. A law that calls it, directly or through a pure caller, is refused by effect, and the compiler's
own procedures of that shape are counted by the S7 meter "by effect" (now 1: `theorems_entered`, types.wap).

The proposal: the kernel reads such a function as a pure function from the values it changes to its result and
those values changed, store → (result, store). A call passes the values in and binds the changed values back to the
names the caller gave. The program runs as before; only proofs see the passing.

Only State is read so. IO, FFI, Async, Eval, Fail and Div stay refused in a proof: their effect reaches past the values
the call is given.

## What it gives

- Laws about code that changes lists and records: `push`, `swap`, a counter's `step`, a builder that fills a list.
- A pure function that changes a list it made itself (pure by [[effect]] today) computes in a proof through the
  acting functions it calls, where today such a call is refused by effect.
- The compiler proof: the compiler's procedures that fill a list or a record get terms; "by effect" goes 0.

## Wiki: old and new text

### wiki/proof.md, "A proof computes and ends", first paragraph

Old:

> A proof must be a value: a function that may run forever, raise an error or act on the world proves nothing, and is
> refused where a proof is wanted ([[effect]]):

New:

> A proof must be a value: a function that may run forever, raise an error or act on the world proves nothing, and is
> refused where a proof is wanted ([[effect]]). A function that only changes values it is given (State) is a value:
> a proof reads it as giving its result and the values it changed, and a call leaves the changed values in the names
> that gave them:
>
> ```wap
> push(xs: list<int>, x: int) := xs.add(x)
> filled() as list<int> := { ys = [1]; push(ys, 2); ys }
> law two: filled() == [1, 2] := refl        // holds: push leaves [1, 2] in ys
> ```

### wiki/effect.md, the State bullet (after "giving it to such a function is State.")

New sentence appended:

> A proof reads a State function as one that gives its result and the values it changed ([[proof]]); a `global` it reads
> or writes is not passed, so a proof refuses it.

## Core cost (estimate, unprobed)

- kernel: none; the passing is ordinary pairs and lets.
- core analyze: the term of a State function is its parameters to a pair of its result and the parameters it changes
  (the effects pass already knows which, `changes_in_place`); a call of one in a statement binds the changed values
  back where the caller's names are (statements.wap `let_read`). Roughly 15–25 lines in terms.wap and statements.wap,
  and the by-effect refusal (terms.wap `by_effect`) goes.
- No new form, no new syntax; the wiki gains the two passages above and one outcome test line (`law two` above).

## Options

1. Adopt: State functions get state-passing terms; the two passages enter the wiki; by effect goes to 0.
2. Keep: State stays refused in proofs; "by effect" stays a counted gap; the compiler proof treats such procedures as
   assumed.

Recommended: 1. It is the general rule (one reading for every State function, no per-function code), it keeps
programs as they are, and the compiler proof needs it.
