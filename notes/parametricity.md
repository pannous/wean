- There's one `bool` for both conditions and propositions. Classical logic is on by default: `excluded_middle(a: Prop): a or not a` is a named axiom, and it shows up in each proof's "rests on" list.  
- **Noncomputable** is an effect, with `! Classical` as another name for it. A run, an `if` or a `while` that rests on an axiom is refused, and the error names the axiom. Proofs may use it freely. `test_effects.wap` covers this.  
- A value can only depend on whether a proof exists, never on which proof. Matching on `A or B` or taking `exists`'s witness to make data is refused. Proofs are erased when the program runs.  

That's Lean's design, and it's the safe way to combine classical logic with dependent types  

A generic `f(T, x: T): T` can already do `if T == bool` with no LEM at all. That's fine as long as nobody relies on parametricity. =>  

Don't add internal parametricity, and don't write laws that assume free theorems, the automatic guarantees that come from "a generic function can't look at its type". In wap those laws are false, and with internal parametricity the classical axiom becomes refutable.  

- If we ever want those guarantees, make them opt-in with a parametric type parameter that the function body can't read. Erasure already finds unread type parameters (`unread_at` in `wap/core/emit/erasure.wap`), so the compiler could check that.  

Bottom line: wap is set up correctly, Lean-style.  