# Dependent types in wap's core: the plan  

A plan, no code. It says what wap is once its own type system is a dependent type theory: how programs read, what  
the compiler is made of and what of it is trusted, in which order it is built, how each step is tested, what can be  
cut and what is open.  

## In short  

- wap's types become a version of the Calculus of Constructions with the nine features asked for (section 1). A type  
  is a term like any other: `vector(int, n + 1)` is a function applied to arguments, and two types are the same when  
  they compute to the same.  
- **Dependent types are part of the core, not a library.** The typing stage of the compiler grows into an  
  *elaborator*, which turns everything a program writes into complete terms, and builds them only through a small  
  *kernel*, the only maker of checked facts. Only the kernel is trusted. The types module holds the vocabulary  
  (`nat`, `list`, `Equal`) in plain wap; the provers are an extension that only `wap check` and proofs load.  
- **The theory covers what a proof can talk about**: wap/kernel and the vocabulary proofs mention  
  (`nat`, `list`, `Equal`, int's laws and the like in wap/types) are typed as kernel terms and their laws proven.  
  wap/core (reader, rules, analyze, emit) stays plainly typed, no `any` and self-build green, but is not elaborated into  
  kernel terms: one typer, not required to make kernel terms of every compiler function. T is finished when (1) the  
  kernel and that vocabulary are typed and their laws proven, (2) `wap check` judges a program's laws through the  
  kernel, (3) the kernel's environment exported to Lean is accepted (notes/theory.md), (4) self-build from the seed is  
  green. A step that serves only the compiler's own source passing the theory is parked.  
- A script stays a script. Precision is added a step at a time and never forced: plain types, subtypes by condition  
  (`type char = text where #it == 1`), types that depend on values, laws, proofs. What the compiler cannot prove it  
  checks when the program runs.  
- The pure, total part of wap is the logic. wap's own effects mark everything else (`Div` may not end, `Fail` may  
  raise, `IO` acts), so a loop proves nothing and no program can add an axiom.  
- The rules are those of Lean 4's kernel, the best-tested rules for exactly this list of features, with four  
  stated departures (section 6). Nothing of Lean itself is used: syntax, elaborator, library and provers are wap's  
  own, written in wap.  
- Size: section 5.3.  

## 1 What is asked  

A version of the Calculus of Constructions with  
1. full dependent types;  
2. inductive types, also mutual ones and ones that recurse nested under other inductive types;  
3. an impredicative, definitionally proof-irrelevant, extensional universe of propositions;  
4. a predicative, non-cumulative hierarchy of universes of data;  
5. quotient types with a definitional computation rule;  
6. propositional function extensionality, a theorem that follows from the quotients;  
7. definitional eta-equality for functions and products;  
8. universe-polymorphic definitions;  
9. consistency: no axiom-free closed term of type `False`.  

Four conditions frame the plan:  
- The theory is wap's own type system, not a second language beside it. The measure is the user's example: a  
  character is a text of length 1, so `char` is a subtype of `text`, by a general rule.  
- Lean's practices are adopted, its front end is not: wap builds and runs with no Lean install. Lean's kernel checks the  
  exported environment in a test, the second opinion; after track T, Lean's library and the proofs its automation finds  
  come in as kernel terms that wap's kernel checks again.  
- Architecture and syntax may be overhauled; anything wap does today may be given up where the theory needs it.  
- Everything needed can be built. The plan describes the target and names the parts workers can start now.  

## 2 The design on one page  

Three layers, each knowing only the one below:  

| layer | what it is | trusted |  
|---|---|---|  
| **kernel** | the theory: ten kinds of term, the rules of typing and of equality by computing, inductive types, quotients, universes. It knows no library word, no effect, no subtype, no overload, no recursion | yes, and nothing else |  
| **elaborator** | the compiler's typing stage: it turns what a program writes (names, overloads, arguments left out, conversions, `match`, loops, recursion) into complete terms, building each one through the kernel's rule functions (LCF), so the kernel never re-checks a finished term | no: a bug here refuses a good program, or builds a term the kernel refuses |  
| **types module and provers** | the vocabulary in plain wap (`nat`, `int`, `list`, `text`, `Equal`, `and`, the effects), and the provers, extensions that write proofs | no: whatever they define or prove passes the kernel |  

What a program writes, and what it is in the theory:  

| a program writes | in the theory it is |  
|---|---|  
| `f(x: A): B := …`, pure and ending | a definition, a term of the type `(x: A) -> B`; it unfolds in types and proofs |  
| `list<int>`, `map<K, V>`, `vector(T, n)` | a function applied to arguments: types are terms, and a type may take values |  
| a one-letter name nothing binds, `T`, `n` | an argument the compiler finds by itself |  
| `class Point { x: int; y: int }` | an inductive type with one constructor: a structure, with fields and eta |  
| `enum Shape { Dot(size: int), … }` | an inductive type; with parameters and indices a family; mutual and nested ones too |  
| `T where condition` | the subset type: a value of `T` with a proof of the condition, the proof gone at run time |  
| `type Color < int` | a new type with a conversion to its parent, put in by the compiler |  
| `T?`, `A or B`, `any` | inductive sums; a value of a part converts into the sum |  
| `and`, `or`, `not`, `implies`, `for x: A`, a comparison | propositions: types in `Prop`; a proof is a term of one |  
| the condition of an `if` | a proposition that can be decided; its branch knows that it holds |  
| `law` | a proposition; with its proof a theorem |  
| a trait | a structure of operations and their laws, found by the compiler |  
| `f(x) := …` with an effect | a function with its effects as facts (`effects of f`), a claim `! IO` checked against them |  
| `quotient(T, same)` | the quotient type |  
| `axiom` | an axiom: the only way to add one, and always reported |  

## 3 How programs read  

### 3.1 A script stays a script  

```wap
names = ["Ada", "Alan"]
for name in names { print "Hello " + name }
names#1                    // "Ada"
```

Nothing in it changes. The compiler finds its terms: `names` is a `list<text>`, the loop is a fold over the list,  
the program is a computation with the effect IO, and `names#1` is in range because the list is written right there.  

### 3.2 Subtypes by condition  

```wap
type char = text where #it == 1

c: char = "a"                      // fine: the compiler computes #"a" == 1
d: char = "ab"                     // refused: "ab" is no char, #"ab" == 1 does not hold
shout(t: text) := t.upper + "!"
shout(c)                           // fine: a char is a text, and the call costs nothing
line = read_line()
if #line == 1 { e: char = line }   // fine: inside the if, its condition is the proof
f = line as char                   // checked when the program runs
initial(name: text where #it > 0): char := name#1
```

In the theory `text where #it == 1` is the subset type: a pair of a text and a proof that its length is 1. The proof  
is a proposition's, so it is gone when the program runs: a char is stored as its text. Going up, from char to text,  
takes the pair's first part and is free. Going down needs the proof, which the compiler computes, finds or checks  
(3.9). Two chars are equal exactly when their texts are: eta for structures and proof irrelevance say so. `x is char`  
asks whether the condition holds.  

This one rule replaces what the compiler handles case by case today: the conversion from char to text, the `'a'`  
literal typed by the place it meets, a case as a narrower type than its enum, `type Color < int`, and named patterns  
used as types (`pattern Adult = {age: >= 18}`). Each is a subset type or a declared conversion.  

### 3.3 Types that depend on values  

```wap
type vector(T, n: nat) = list<T> where #it == n
type position(xs: list<T>) = nat where 1 <= it and it <= #xs
type matrix(m: nat, n: nat) = vector(vector(number, n), m)

dot(a: vector(number, n), b: vector(number, n)): number := sum(a .* b)
dot([1, 2, 3], [4, 5, 6])          // 32
dot([1, 2, 3], [4, 5])             // refused: b is a vector(number, 2), dot takes two of one length
append(a: vector(T, m), b: vector(T, n)): vector(T, m + n) := a + b
multiply(a: matrix(m, n), b: matrix(n, p)): matrix(m, p) := …
at(xs: list<T>, p: position(xs)): T := …       // the type of i names the argument before it
```

`T`, `m`, `n` and `p` are one-letter names nothing binds, so they are arguments the compiler finds from the others.  
`vector(int, 2 + 1)` and `vector(int, 3)` are one type: the kernel computes. The wiki's spellings of sized lists  
(`char[3]`, `26 * char`) are spellings of `vector`. Units of measure work the same way: a quantity's dimension is an  
argument of its type, so `3m + 2s` is refused when it is compiled.  

### 3.4 Inductive types  

```wap
enum nat { zero, successor(n: nat) }                              // the prelude's; 0, 1, 2 … are its literals
enum list<T> { empty, item(first: T, rest: list<T>) }             // the prelude's; [a, b] is its literal
enum Tree { leaf(value: int), branch(children: list<Tree>) }      // nested: Tree under list
enum Expression { number(n: int), block(body: list<Statement>) }  // mutual: the two name each other,
enum Statement { show(e: Expression), assign(name: text, e: Expression) }   // no keyword needed
enum Even: nat -> Prop { zero: Even(0), step(e: Even(n)): Even(n + 2) }     // a family of propositions
enum Equal(a: T): T -> Prop { refl: Equal(a, a) }                 // the prelude's equality
```

`enum` and `class` keep their spelling and gain what the theory needs. What is written after the name is the same  
in every case: the parameters, `T` of `list<T>` and `a` of `Equal`. What differs from case to case stands in the  
result type after the head (`: nat -> Prop`), and each such case writes its own result (`zero: Even(0)`). Each enum  
gets its recursor from the kernel, `nat.recursor`; a program rarely calls it, it writes `match` and recursion.  

### 3.5 Propositions, laws and proofs  

```wap
double(n: nat): nat := match n { zero => 0; successor(k) => double(k) + 2 }

law double(n) == n + n                          // stated: tested, and proved when the provers can
law double_even(n: nat): Even(double(n)) :=     // proved by a program whose type is the statement
	match n { zero => Even.zero; successor(k) => Even.step(double_even(k)) }
```

| a proposition | is the type | a proof of it is |  
|---|---|---|  
| `A and B` | a structure of two proofs | a proof of each |  
| `A or B` | a sum of two cases | a proof of one |  
| `A implies B` | `A -> B` | a function from proofs of A to proofs of B |  
| `not A` | `A -> False` | a function from proofs of A to the empty proposition |  
| `for x: T` then `P(x)` | `(x: T) -> P(x)` | a function giving a proof for each x |  
| `Equal(a, b)` | the prelude's equality | `refl`, when both sides compute to the same |  

A comparison is a proposition, and one that can be decided has a value: `if`, `while` and `bool` places compute it.  
`==` is a type's test for equality, a function that answers yes or no. For the test the compiler derives (enums,  
classes, lists, texts, whole numbers) it also proves that the test says yes exactly for equal values, so in a law  
`a == b` reads as `Equal(a, b)` and laws rewrite with it. A type's own `equals` and the floats' `==` (which is not  
yes for a NaN with itself) are tests only: a law about them states what the test answers.  
Proofs are programs: `match` is a proof by cases, a call of the law itself on a smaller value is the induction  
hypothesis, a call of another law uses that law. Beside that there are three prover words: `by` hands the rest to  
the provers, with the laws to use (`by add_commutes`); `chain` writes a chain of equal steps; `assume` leaves a gap,  
which becomes an axiom the reports name. `wap verify` prints a verdict per law: Proved, Tested, FAILED with a  
counterexample, or Assumed. `axioms of double_even` lists every axiom a law or function rests on.  

### 3.6 Quotients  

```wap
class fraction { top: int; bottom: int where it != 0 }
same_value(a: fraction, b: fraction) := a.top * b.bottom == b.top * a.bottom
type rational = quotient(fraction, same_value)

half: rational = fraction(1, 2)
half == fraction(2, 4)                          // yes, and in a law they are equal, not merely alike
sign(q: rational): int := q.lift(f => sign(f.top * f.bottom))
top(q: rational): int := q.lift(f => f.top)     // refused: top differs on 1/2 and 2/4
```

A function leaves a quotient only through `lift`, with a proof that it gives equal results on values the relation  
joins. The compiler looks for that proof as for any obligation; it cannot be checked at run time, so without it the  
function is refused. `lift` applied to a value made by `quotient.of` computes to the function applied to it: that is  
the definitional computation rule. At run time a rational is a fraction and `lift` is a call.  

The library uses it for `rational`, for `set<T>` (lists up to order and repeats) and for `i64` (integers up to  
2^64). Function extensionality is a theorem of the prelude, proved from the quotient. A type is a  
quotient only where `quotient(…)` is written: a class that defines its own `equals` stays a class with a test of its  
own (3.5), so no script is asked for a proof.  

### 3.7 Universes  

```wap
identity(a: T): T := a
identity(3); identity(int); identity(Type)      // one definition, used at three levels
```

`Prop` is the universe of propositions, `Type` that of data, `Type(1)` that of types such as `Type` itself, and so  
on. `Sort(u)` names any of them: `Prop` is `Sort(0)`, `Type(u)` is `Sort(u + 1)`. A program rarely writes a level:  
`T` above stands for a type of any level, found at each use, and a level letter nothing binds is a parameter like  
`T` is. Levels do not include each other: `int` is a `Type` and never a `Type(1)`. What should serve at several  
levels is polymorphic, as `identity` and `list` are.  

### 3.8 Effects  

```wap
greet(name: text) := print "Hello " + name      // found: unit ! IO
effects of greet                                // IO
total(xs: list<int>): int := { s = 0; for x in xs { s += x }; s }   // pure: a variable and a loop are no effect
loop(): False := loop()                         // found: False ! Div. It runs; it proves nothing
law oops: False := loop()                       // refused: loop may not end (Div), a proof must be pure
```

The effects are the ones wiki/effect.md names, found by the compiler as today's wiki says, and now part of the  
type: `(text) -> unit ! IO`. Section 9 says what each is in the theory.  

### 3.9 Prove or check  

Every condition a type puts on a value is an obligation: the index is in range, the divisor is not zero, the text  
has length 1, the lengths agree. For each one the compiler does the first of these that works:  
1. it computes it: `"a"` is a char because `#"a" == 1` computes to yes; a condition that computes to no is refused  
   at once;  
2. it finds it among the facts in scope: a parameter's own condition, the condition of the `if` or `match` arm  
   around it, a proved law;  
3. it asks the provers;  
4. it checks it when the program runs, where the condition can be decided: the check raises naming the condition,  
   and the function gets the effect Fail;  
5. it refuses, naming the condition and the fixes: state it as a parameter's condition, or test it with `if`.  

A proof, which refuses a function that is not pure by inference, and `wap check --strict` for a whole program, stop after step 3: every obligation is then  
proved or the program is refused. `wap check` lists the obligations left to run time, so a program's assurance rises  
without touching its source, as wiki/laws.md says of laws. A function's effect depends on what the provers find, so  
their work is counted in steps like the kernel's: the same program has the same effects on every machine.  

### 3.10 Sums: unions, optional values, any  

```wap
s: int or text = 3
show(n: int) := "number"; show(t: text) := "text"
show(s)                        // "number": the call distributes over the cases of s
x: any = [1, "a"]              // a data node; typed values convert into it
n: int = x#1                   // checked when the program runs: the way out of an any is always a check
```

A union is a sum of its parts, flat and without order (`text or int` is `int or text`, `int or int` is `int`), `T?`  
the sum of `T` and ø, `any` the inductive type of data nodes (wiki/node.md), nested under list. A function inside  
an `any` is a handle; calling it has the effects Div and Fail, since nothing says that it ends or what it takes. A  
call whose argument is a sum and whose definitions take single cases distributes over the cases: the compiler  
writes the `match`. That one rule gives run-time dispatch on unions, on `any` and on a class with its extensions.  

### 3.11 What the reader needs  

Checked with `wap format` on today's compiler: the reader takes every spelling of this section as it is. Two need a  
shape rule: an enum's result type written before its brace (`enum Even: nat -> Prop { … }`), and the effect of a  
function type (`(text) -> unit ! IO`), where a `!` after a type is glued to it today as the required mark, `unit!`.  
New words: `Prop`, `Type`, `Sort`, `where` after a type, `quotient`, `axiom`, `assume`, `by`, `chain`, `axioms of`  
and the command `wap check`.  

A program may also write what the compiler otherwise finds: a level in square brackets glued to a name  
(`identity[1](int, 3)`), a type argument in its place, and a recursor called with its motive  
(`nat.recursor[1](n => nat, 0, (k, double_k) => double_k + 2, n)`). The kernel's own tests are written this way  
(notes/theory.md "The explicit spellings").  

The type words need no new form, because each one is the kernel's typing or an ordinary library word:  
- `x : T` and `x as T` are one ascription. It checks when x already has type T. Otherwise it calls the library's  
  conversion for that pair of types (`π as int`, `"1h 30m" as Duration`). After a signature, `:` and `as` declare the  
  same result type.  
- `to` is an alias of `as` (`convert text to int`). The `to` that starts a definition (`to add a to b: …`) is a  
  different word, told apart by where it stands.  
- `is` checks a value against a type and narrows it on the branch it guards.  
- `->` and `→` write only function types (Pi). `=>` and `↦` write only functions (lambda).  
- `read text as int` picks the overload whose result is the type wanted.  
- `for x: T` before a body is one binder, and `∀` and `∃` are aliases of `for` and `exists`. The body's type  
  decides what the binder means:  
  - When the body is a proposition, the binder is Pi, and its proofs are functions of x.  
  - When the body is an action, the binder is the loop, run for every x of its domain (`for i in 1...3: print i`).  
    `for x in S` is `for x: T` with `x in S` as a premise.  
  Both are the kernel's Pi and lambda, typed by the stage-3 kind rules.  
The core cost is nothing.  

## 5 The compiler  

### 5.1 Stages  

| stage | reads | writes | trusted |  
|---|---|---|---|  
| read, operators, shape rules, declare, declared rules, lower, bind | text | bound statements: the program in the plain forms (call, block, define, function, get, set, if, case, try, while, return, break, continue) | no |  
| elaborate (core/analyze) | bound statements | the same statements with their facts: every definition a complete term with its type, every instance chosen, every conversion and proof written out, each fact built by the kernel | no |  
| the kernel | the rule applications elaborate makes, one per row of 6.3 | checked facts `Checked(term, type)`, which only its rule functions make, and the environment: each declaration accepted, or the compile refused; the kernel checks each declaration whole as analyze finishes it; a node's facts are read only once the kernel has accepted their declaration, and a refused declaration's facts are never read | yes |  
| emit, encode | the statements and their checked facts; types, levels and proofs emit nothing; each constant runs by its body (9.7) | the wasm module | for what runs only |  

Elaborate is today's type, kind rules and elaborate (wap/core/analyze), grown in place. The kind rules (stage 3)  
fire in it, on a node once its type is known. The kernel is no stage of its own: elaborate builds every fact through  
the kernel's constructors (LCF), so nothing checks the statements a second time. The stage contract of  
the stage list at the head of wap/compiler.wap holds as before: each stage reads one language and writes one.  

Three lines through the stages:  

| the program writes | the term the kernel checks | what runs |  
|---|---|---|  
| `shout(c)`, with `c: char` | `shout(c.value)`: the conversion from the subset type is written out | `shout(c)`: a char is stored as its text |  
| `d: char = "a"` | the pair of `"a"` and a proof of `#"a" == 1`, found by computing | `"a"` |  
| `law double(3) == 6` | a theorem: `refl`, of the type `Equal(double(3), 6)` | none: a proof does not run |  

### 5.2 The tree  

- `wap/kernel/`: the theory. `forms.wap` (today's kernel forms), `primitives.wap` (one row per host operation), the  
  terms, levels, reduction, equality, typing, declarations, inductive types, quotients, numbers. No other folder is  
  trusted.  
- `wap/core/`: the machinery. `parse/` and `rules/` as today, `analyze/` grown into the elaborator, `emit/`.  
- `wap/types/`: the language every program gets, in plain wap: the logic (`Equal`, `and`, `or`, `exists`,  
  `Decidable`), numbers, lists, texts, maps, optional values, the effects and the computation type, the conversions.  
- `wap/prove/`: what only `wap check` and proofs load: the provers, the second opinion and its export,  
  the arithmetic proofs.  

### 5.3 Size  

The whole compiler (wap/core, wap/kernel, wap/types, sugar, compiler.wap and nodes.wap) is guided by a ballpark of  
17,000 lines, not a gate: a step that needs more lines gets them without a question.  
`scripts/compiler-growth.sh --measures` prints the lines by this count, the census's and the self-compile's ceilings  
with every raise, and the files the plan deletes that are still there: the analyze files letters.wap, fits.wap,  
conditions.wap and matching.wap. Outside the count, in wap/prove, which only `wap check` and proofs load: the provers,  
the second opinion and its export, the arithmetic proofs and the door `wap check`. The size limit of wap's source  
(test/wap/ratchet_census.sh) is raised by hand with each step that lands, by what the step measured.  

### 5.4 Core knows no library word  

The kernel and the elaborator name no library word. Where a mechanism needs one, the types module binds it by a  
declaration:  
- **numbers**: which type number literals belong to, and which functions the arithmetic shortcuts stand for (6.7);  
- **quotient**: which type is the equality (6.6);  
- **texts**: a text literal is the kernel's second literal, typed by the library's function from a list of code  
  points; where a rule asks for a constructor it opens into that function applied to the list of its code points,  
  each a number, as Lean's string literal does (`texts(text_of, list.empty, list.item)`, notes/theory.md). The  
  kernel has two literals, the natural number and the text;  
- **conversions, instances, the computation type, decidable conditions**: declarations of the types module that the  
  elaborator's general mechanisms read (section 8); spellings such as `T where c`, `T?` and `if` reach library  
  functions through rules in sugar/.  

### 5.5 The question: in the core, not a library?  

Yes. The kernel and the elaborator are the compiler's core, and wap's own types are the theory's types. A library  
could only check terms handed to it as data, beside a language whose own types stay loose: `char` would not be a  
subtype of `text`, and a law would speak about a copy of the program instead of the program. What stays library is  
vocabulary and proof search: the types module and the provers, which the kernel checks like any program.  

The trust a library would have offered is kept: the kernel is one folder, the only maker of checked  
facts, and shares no code with the elaborator. A bug anywhere else can refuse a good program; it cannot make a false law pass,  
short of a compiler that builds the kernel itself wrongly (10.2).  

## 6 The kernel  

The rules are Lean 4's kernel's, stated here as wap builds them, with four departures. Three only narrow what is  
accepted: the natural number and the text are the literals (a text opens into a library function of its code points); no library name  
is written in the kernel, each is bound by a declaration (5.4); a projection is allowed only out of a structure that  
does not hold itself. One adds equalities, and has its own argument: arithmetic on literals is switched on by  
theorems instead of being built in (6.7). Every rule has a test on both sides: something it accepts and something  
it refuses (section 11).  

### 6.1 Terms  

| term | fields | meaning |  
|---|---|---|  
| bound variable | index | counts the binders between the variable and its own |  
| free variable | identity | a binder the kernel is inside of; its type lies in the local context |  
| sort | level | `Prop`, `Type(u)`, `Sort(u)` |  
| constant | name, levels | a declared name at its level arguments |  
| application | function, argument | |  
| function | binder name, domain, body | `x => b` |  
| function type | binder name, domain, body | `(x: A) -> B`; `A -> B` when the body ignores the binder |  
| let | name, type, value, body | |  
| number | a natural number below 2^63, an i64 | a literal |  
| text | its code points | a literal, opened into the bound function of the list of its code points |  
| projection | structure name, field index, term | a field of a structure value |  

A level is zero, a successor, `max`, `imax` or a parameter name. Terms are complete: no hole, no overload, no  
argument left out, no conversion left unsaid. Each node keeps its hash and how far its bound variables reach, which  
keep substitution and the caches cheap.  

### 6.2 Universe levels  

A level stands for a natural number once its parameters are given. `imax(u, v)` is 0 when `v` is 0 and `max(u, v)`  
otherwise.  
- Two levels are equal when they agree for every value of their parameters; `u <= v` is asked the same way. Both are  
  decided on a normal form, splitting a parameter under an `imax` into the cases zero and successor.  
- **Non-cumulative**: no rule moves a type from `Sort(u)` into `Sort(u + 1)`. Two sorts are equal only at equal  
  levels, and `<=` is asked in one place only, the size of a constructor's field (section 7).  
- **Universe polymorphism**: a declaration lists its level parameters; a use of the constant gives exactly as many  
  levels, which replace the parameters in its type and value. The kernel has no level to solve: the elaborator finds  
  them.  

### 6.3 Typing  

| term | its type | checked |  
|---|---|---|  
| `Sort(u)` | `Sort(u + 1)` | every level parameter is declared |  
| constant | its declared type at the given levels | the number of levels is exact |  
| free variable | the type of its binder | |  
| `f(a)` | the result type of `f` with `a` put in | the type of `f` computes to a function type; the type of `a` equals its domain |  
| `(x: A) => b` | `(x: A) -> B`, where `B` is the type of `b` | `A` is a type |  
| `(x: A) -> B` | `Sort(imax(u, v))` for `A: Sort(u)` and `B: Sort(v)` | both are types |  
| let | the type of the body with the value put in | the value's type equals the declared type |  
| number | the bound number type | a numbers declaration exists (6.7) |  
| projection | the field's type, earlier fields put in as projections | the term's type is a structure: one constructor, no indices |  

The `imax` in the function type is both universe rules at once. A function type that ends in a proposition is a  
proposition whatever it ranges over: impredicative. Every other function type lies at the larger of its two levels:  
predicative.  

Projections out of a proof are narrowed: from a structure that is a proposition only a proof may be projected, and  
no field whose type mentions an earlier data field. Without this the witness of an `exists` could be read out.  

### 6.4 Computing  

One step at a time, to the head of the term:  
- **beta**: a function applied to its argument;  
- **zeta**: a let, by putting the value in;  
- **delta**: a definition or theorem by its value; an axiom and an opaque constant never unfold;  
- **iota**: a recursor on a constructor takes that constructor's rule. For a structure the value is first expanded  
  into its constructor (eta), never for a proposition. For a type with the K property (a proposition with one  
  constructor without fields, like `Equal`) the value need not be a constructor: the constructor is built from the  
  value's type and used once its type equals the value's type;  
- **projection**: a field of a constructor application is that argument;  
- **quotient**: `quotient.lift(f, respects, quotient.of(a))` computes to `f(a)`, and  
  `quotient.induct(h, quotient.of(a))` to `h(a)`;  
- **numbers**: where a rule asks for a constructor, a number is zero or the successor of the number before it, one  
  step at a time; the shortcuts of 6.7 compute arithmetic on two numbers at once.  

### 6.5 Definitional equality  

Two terms are equal when the first rule that applies says so:  
1. they are the same tree; two sorts at equal levels; two equal numbers;  
2. two binders of the same kind: equal domains, then equal bodies under one fresh variable;  
3. **proof irrelevance**: the type of the terms is a proposition and their types are equal;  
4. definitions are unfolded step by step, the one declared later first, with a stop as soon as the heads agree;  
5. two constants of one name at equal levels; one free variable; two projections of one field of equal terms; two  
   applications of equal heads to equal arguments;  
6. **eta for functions**: `f` equals `x => f(x)`: a function is compared with another term by applying both;  
7. **eta for structures**: a constructor application equals any term of its structure type whose projections equal  
   its arguments (`p` equals `Pair(p.first, p.second)`); only for a structure: one constructor, no indices, not  
   recursive;  
8. **unit eta**: two terms of a structure without fields are equal when their types are.  

Function types are the dependent products and structures the products with fields, so rules 6 and 7 are the  
eta-equality "for functions and products" of the list. The caches of this check are keyed by the whole term, and  
the answer for an open term is kept only while its variables live. The kernel counts its steps: a declaration  
that runs out of the budget is refused as "gave up", never accepted, and the count is the same on every machine.  

### 6.6 Declarations  

| declaration | checked |  
|---|---|  
| axiom | its type is a type |  
| definition | the same, and the value's type equals the declared type |  
| theorem | as a definition, and its type is a proposition |  
| opaque | as a definition; its value is never unfolded |  
| inductive block | section 7 |  
| quotient | once, naming the equality type, whose shape is checked; it adds `quotient`, `quotient.of`, `quotient.lift` and `quotient.induct` with fixed types |  
| numbers | once, naming the number type and the truth values, whose shapes are checked, and for each shortcut its function and the theorems that license it (6.7) |  

For all of them: the name is new, the level parameters are distinct, no undeclared level parameter and no free or  
loose variable occurs. Constructors and recursors are made by the kernel, never handed to it.  

How a constant runs is no declaration and no business of the kernel: the bodies programs run by are the statements  
the emitter reads (9.7); the kernel is asked only the ordinary question whether a term has a type.  

The standard axioms are declared in the prelude with the word `axiom`, like any other: `proposition_extensionality`  
(two propositions that imply each other are equal: the "extensional" of feature 3) and `quotient_sound` (values the  
relation joins are equal in the quotient). `function_extensionality` is a theorem resting on `quotient_sound` alone.  

### 6.7 Numbers  

A number literal is a short way to write `successor(successor(… zero))`, and arithmetic on two literals is a  
shortcut through definitions. The kernel holds eight shortcuts: add, subtract, multiply, power, divide, remainder, equal  
and at most. Gcd, the bit operations and log2 are library functions over them. Each shortcut has the  
equations that fix its function on every literal: for addition `m + 0 == m` and `m + successor(n) ==  
successor(m + n)`; divide and remainder together, `m / n * n + m % n == m`, `m / 0 == 0` and  
`m % successor(n) <= n`. The numbers declaration switches a shortcut on for a library function by naming theorems  
of these statements.  

A proved equation becomes a computed one here, so the checks are the rule:  
- the number type has exactly the shape of the natural numbers: one type, no parameters, a case without fields and  
  a case with one field of the type itself; the truth values are a type of two cases without fields, and the  
  declaration says which is yes;  
- each function has exactly its type, without level parameters;  
- each statement is built by the kernel from the bound names and compared exactly with the theorem's;  
- no axiom lies in what the theorem and the function rest on, opaque values read too;  
- an equation names only bound names and shortcuts switched on before it;  
- a shortcut fires only on its bound constant applied to two literals.  

A count literal has one spelling: a Numeral up to the largest i64 and a Large, a magnitude of any size  
(kernel/magnitude.wap), past it, so a shortcut computes at every size. A power past its limit does not fire, and the  
term is left to the definitions and the step budget. A function without its theorems gets no shortcut, and no library  
name is written in the kernel.  

### 6.8 What the kernel does not have  

No recursion and no termination check (recursion exists only as recursors); no effects; no subtypes, conversions,  
overloads, implicit arguments or holes; no library word; no "trust me" declaration; no evaluation by compiled code;  
nothing about how a program runs.  

## 7 Inductive types  

A block declares one or more types with their constructors. `enum` and `class` are its spellings: a parameter list  
after the name, the indices in the result type, a class being a block of one type with one constructor. The checks,  
in order:  
1. **Header**: all types of the block share the parameters and the universe of the result; each is  
   `(parameters) -> (indices) -> Sort(l)`.  
2. **Constructors**: each starts with the same parameters and returns its type applied to exactly those parameters  
   and then the indices. Every other occurrence of a type of the block, in a field, carries exactly those  
   parameters too.  
3. **Universes**: a field's universe is at most the type's, unless the type is a proposition, which may hold  
   anything. A type in `Sort(u)` may or may not be a proposition, so it obeys both sides.  
4. **Strict positivity**, after computing each field's type: a type of the block may occur only as the result of a  
   field's function type, never in an argument position of it and never inside the indices.  
5. **Elimination**: a type that can be a proposition has a recursor into `Prop` only. The exception, which may  
   eliminate into any sort: a single type with no constructor (`False`), or with one constructor whose every field  
   is a proof or appears in the result's indices (`and`, `Equal`, accessibility). So `or` and `exists` cannot be  
   taken apart into data.  
6. **Recursors**, one per type: the parameters, one motive per type of the block, one minor premise per constructor  
   with an induction hypothesis for every recursive field, the indices, the major premise; and one computation rule  
   per constructor.  
7. **Flags**: K (a block of one type that is a proposition with one constructor without fields); structure (one  
   constructor, no indices, not recursive), which opens projections and eta.  

**Mutual types** are one block: the motives and the positivity check range over all its types together. A program  
writes no keyword: enums that name each other are grouped by the elaborator.  

**Nested types** occur under another inductive type, as in `branch(children: list<Tree>)`. They are allowed only in  
the parameters of an earlier inductive type and only without loose variables. Each distinct container at its  
arguments (`list<Tree>`) becomes one more type of the block with the container's constructors copied in; the plain  
block is checked (a container that uses its parameter negatively fails positivity right there), the recursors are  
made, and the extra types are turned back into the container in every result.  

For each block the elaborator adds ordinary definitions the kernel checks like any other: case analysis, the helper  
structural recursion is built on, that constructors are distinct and injective, the size of a value, decidable  
equality, `show`.  

**Where two rules of this plan meet.** By the checks above a type cannot hold itself under a subset type whose  
condition speaks of it, under a quotient or under an opaque type: `class Quad { parts: vector(Quad, 4) }`, a  
`list<Tree> where #it > 0`, a `set<Tree>` are all refused by strict positivity, and the refusal names the fix:  
declare the plain type and state the condition as a `where` on its uses.  

## 8 The elaborator  

The elaborator is where wap stays wap: everything a program may leave unsaid is found here and written into the  
term. It is the larger half of the work and none of it is trusted.  

| a program leaves unsaid | the elaborator | practice adopted |  
|---|---|---|  
| arguments: letters, levels, `_` | finds them by unification, first-order and for patterns; what it cannot find it reports by name | implicit arguments with holes solved in a second pass |  
| which overload | by the argument types, then by the type wanted; equal fits are refused naming both | overloads chosen with the expected type |  
| conversions | puts in the declared conversion where the type wanted differs: subset to parent, case to enum, part to sum, the number tower; the path between two types must be the only one. A conversion lifts through a list, an optional value and a map's values (a `list<char>` where a `list<text>` is wanted): in the term a map over the container, at run time nothing where the conversion itself costs nothing | coercions as declared functions |  
| operators on unlike types | converts both sides to the type they join in, then applies the operator there | one rule for binary operators |  
| trait instances | builds the structure from the overloads in scope; a trait with laws needs their proofs | type classes, found by search |  
| `match` | compiles it to case analysis on recursors; checks that the cases cover; solves the indices | dependent pattern matching by case trees |  
| recursion | structural, else by a measure, else the effect Div (9.3); proves the equation a recursive function was written with as a theorem | recursion compiled to recursors |  
| statements | blocks, variables, loops and exits become terms (9.5) | `do` blocks compiled to terms |  
| untyped parameters | elaborates the template at each use | |  
| obligations | prove or check (3.9) | proof obligations sent to automation |  
| nothing: an elaborated term the kernel refuses | reports a compiler bug, with the declaration | the kernel as the only judge |  

Its messages use the canonical words and name a fix, as every wap message does.  

**The provers** are functions from a goal to a proof term: by computing; by a fact in scope; by rewriting with  
proved laws; by the normal form of ring expressions; by linear arithmetic over the whole numbers; by induction along  
a function's own recursion. `by` and steps 2 and 3 of "prove or check" call them. The provers live in  
wap/prove, which only `wap check` and proofs load. Whatever a prover returns is checked by the kernel, so a  
wrong prover proves nothing.  

**What runs.** The emitter skips what does not run: types, levels, proofs, arguments that are types or proofs. A structure with  
one field left is that field, so a subset type is its value and a quotient its representative. A recursor never  
reaches the emitter: a recursive function runs by its body as written (9.7). A polymorphic function is copied per  
type where the set of copies is finite, as today; where it is not, and for a value whose type is computed only  
when the program runs, the value has the one boxed layout an `any` has. A statement that reaches an axiom of data  
is refused: an axiom has no value to run.  

## 9 Totality and effects  

A term of the theory must end and must not act, and wap programs loop, raise, read files and change variables. The  
effects wiki/effect.md already names draw the line, and the compiler finds them.  

### 9.1 What a function is in the theory  

| a function that | has | in the theory it is |  
|---|---|---|  
| computes a value, covers every case and ends | no effect | a definition: it unfolds in types and proofs |  
| may raise | Fail | a definition whose result is `T or Error`: failure is a value, `try` is its `match` |  
| may not end | Div | an opaque constant of a computation type: it runs, it never unfolds |  
| acts on the world: IO, State, FFI, Async, Eval, Unsafe | those | a function into a computation type; the host operations in it are opaque |  

A type or a proof may use functions of the first two rows only, one with Fail as the function into `T or Error`  
that it is: `vector(int, read_number())` is refused. Allocation, which wiki/effect.md reports, is no effect of the  
type: building a value is pure.  

### 9.2 Computation types  

`T ! IO` is `Eff(IO, T)`, an opaque type of the prelude. The theory knows three things of the computation types  
and nothing else: `pure` makes a computation of a value, `bind` runs one and hands its value to the next, and every  
computation type has a member, the computation that never returns. These, the host types (a float, a file) and  
every host operation are opaque constants: each has a value the kernel checked, built from that one member, and  
none is ever unfolded. There is no world to build, to compare or to use twice, and nothing to hide from a program.  
Three things follow, and they are the whole of what consistency needs from effects:  
- every computation type has a member, so an opaque constant of such a type needs no axiom: host operations and  
  functions that may not end add none;  
- the value of a computation can be used only inside another computation, so a pure term cannot run one, and a  
  proof returned by a computation is not a proof;  
- nothing false about the world can be proved, because nothing about it can be proved at all: what a computation  
  does is no term of the theory. Laws speak of pure code.  

The effect set is part of the type and has one written form, a yes or no for each effect and then the program's  
own events in order, so two spellings of one set are one type, and the kernel's own type check holds a function to  
every bound written (`! IO`), and a proof to the inferred effects being none.  

The opaque types need no rule and no axiom: the prelude declares one opaque constant, a family of pairs of a type  
and a member of it. `Eff(e, T)` is the first part of the pair at `e` and `T`, the computation that never returns  
the second.  

A function that takes a function is elaborated once for pure arguments and once for effectful ones, from one  
source, as an untyped function is elaborated per argument type.  

### 9.3 Ending  

The kernel has no recursion, only recursors, which always end. The elaborator turns a recursive function into a term  
over recursors, trying in order:  
1. **structural**: every recursive call is on a part of an argument of an inductive type; also across a mutual  
   group and under a nested type;  
2. **by a measure**: a natural number computed from the arguments that every recursive call makes smaller, or a  
   tuple of such numbers, ordered by its first part first. The default is the sum of the arguments' sizes,  
   `decreasing m` names another. That it gets smaller is an obligation for the provers. The term recurses  
   structurally on a bound for the measure, one bound per part of a tuple, so it computes in the kernel as fast as  
   the function recurses; where a bound is used up the term needs no value, since the proof that the measure lies  
   below the bound rules that case out;  
3. **accessibility**: recursion over any relation proved well-founded, through the library;  
4. otherwise the function has the effect **Div**: it is an opaque constant of a computation type, it runs as  
   written, and laws about it stay at Tested.  

`for` over a list or a range always ends. `while` needs a measure or is Div. Step 4 is never an error: a script  
needs no proof.  
A build decides only closed obligations and assumes the rest: a loop whose counting measure it finds is taken to end,  
and wap verify proves it does; a recursion by a measure is Div in a build.  

### 9.4 Covering  

Every `match` covers its cases or ends in `other`. An operation that cannot answer for every value says so in a  
condition of its parameter: `xs#p` takes a `position(xs)`, `a / b` a divisor that is not zero, `x!` a value that is  
not ø. The condition is an obligation of the caller: proved, or checked with the effect Fail (3.9). A run-time  
check is the library function that turns a decidable proposition into its proof or a raised error; no primitive is  
needed for it.  

### 9.5 Statements are no effect  

A local variable, a loop and an early exit are ways to write a function, not actions on the world. The elaborator  
turns them into terms: an assignment is a new binding of the name; the variables a branch assigns are its result; a  
`for` is a fold with those variables as its state; `return`, `break` and `continue` are a mark in that state;  
a list, a map and an instance are shared, as in Python (wiki/Footguns.md "Aliasing"): `xs#i = v`, `p.x = v` and a  
method that changes its receiver change the one value every name of it sees. A write to a value the function made  
itself and gave no second name is a new binding of that name, so `k.inc()` on a local `k` binds `k` again; a write  
through a parameter, a capture, a global or a second name (`ys = xs; ys.add(2)`) is State, inferred as the  
function's effect, and a name ending in `!` (`sort!(xs)`) claims it, checked. So `total` in 3.8 is a pure, total  
function, and laws about it can be proved; `grown() := { xs = [1]; ys = xs; ys.add(2); xs }` gives `[1, 2]`, has  
State, and its laws are Tested, never Proved. Since an assignment is a new binding, a name may be given a value of another type and  
holds that type from there on; where two paths meet, it holds the union of what they left it with.  

An `emit` used as a value is no action either: it is an argument the compiler passes down from the handler that  
answers it, and the effect that names the event says the function takes it. What does act: a variable a nested  
function writes (`nonlocal`, `global`) is a cell, which is State, as a `shared` value is; the host is IO.  

### 9.6 What a proof may use  

| | in a type or a proof |  
|---|---|  
| a pure, total function | by its definition |  
| a function with Fail | by its definition, its result an error or a value |  
| a function with Div or a world effect, a host operation | by its type only, and only inside a computation |  
| a law that is Proved | as a theorem |  
| a law that is Tested or FAILED | not at all |  
| an `axiom`, an `assume` | yes, and every report names it |  

### 9.7 What runs  

Each constant runs by its statements as written, the ones the emitter reads with their checked facts; the  
kernel checks their translation (9.5), never runs it. A loop runs as a loop, an assignment and a write as a store,  
not as the fold and the new bindings the kernel checked: that the statements do what the translation says is  
believed for what runs, and tested by every law run on values (10.2). For most constants the statements are their  
value. Three kinds differ:  
- a recursive function runs by its recursion as written, not by its term over recursors. The emitter takes that body  
  only with a theorem the kernel checked: that the constant equals the body, where the body's calls of itself are  
  the constant. A function that may not end has no such theorem and needs none: nothing is proved of it;  
- a function of the prelude may run by a host operation (`int` addition by the machine's): its body is a `prim`;  
- a type of the prelude runs by a host layout: its constructors and its case analysis have `prim` bodies, so a  
  `nat` runs as a number and a text as its bytes, with the wasm layouts of today. This is the same table and the  
  same mechanism, and core names no library word for it.  

Every body is checked by the kernel's ordinary typing to have its constant's type. What stays believed for what  
runs: that a `prim` does what the definition it stands for says, and that a recursion proved to end does end when  
run. Both are tested by every law run on values (10.2).  

## 10 Consistency  

### 10.1 The argument  

Feature 9 is no rule and cannot be tested, and no system of this strength proves it about itself. It is an argument  
in three steps; for each the plan says what carries it.  

**The rules have a model.** Read every term as a set. `Prop` is the two truth values, and a proposition is empty or  
has one member, so all its proofs are equal. `Type(u)` is the sets below the u-th of a ladder of ever larger  
universes of sets. A function type is the set of functions, and one that ends in a proposition is true exactly when  
every instance is: that is why impredicativity is harmless there and nowhere else. An inductive type is the  
smallest set closed under its constructors, which exists because of strict positivity and fits its universe because  
of the field rule. A quotient is the set of classes. In this reading every rule of sections 6 and 7 is true: terms  
the kernel calls equal are the same set, a term of a type is a member of it. `False` is the empty set, so no term  
has it. The reading makes the two standard axioms true as well, and choice.  

The standing of that argument: the model is published for these rules without eta for structures, projections,  
mutual and nested blocks and number literals. Three of those have short arguments of their own: eta holds for  
tuples of sets; a projection is a recursor applied; a shortcut is licensed by theorems, whose equations are true in  
the model, where the numbers are exactly the literals. That a mutual block is one family over a tag, and that a  
nested block may be rewritten into a mutual one before it is checked, is believed as it is for Lean: it is used  
daily and has no published proof. The model needs set theory with a ladder of large sets, the usual price of a  
universe hierarchy. No system of this family has a finished machine-checked proof for all its rules together, and  
the plan claims none.  

**Nothing outside the kernel can add a rule.**  
- The elaborator, the sugar rules and the provers only build terms, and every term is checked whole.  
- Effects add no axiom (9.2), and the body a constant runs by is no declaration: the kernel never reads one.  
- Erasure and the emitter come after the check and feed nothing back: the kernel computes by its own rules, never  
  by running compiled code.  
- An axiom enters only by the word `axiom` or `assume` in a source file, and `axioms of` and `wap verify` name it.  

**The kernel follows the rules.**  
- It is small and has no escape hatch (6.8).  
- Every pitfall of 10.4 is a test that must end in a refusal naming the rule.  
- A second opinion: wap writes every accepted declaration to a file in the export format of Lean's kernel, and an  
  independent checker of that format must accept it. The rules being the same is what makes this possible. It is a  
  test, not a dependency.  
- The stage builds: the compiler that passes its own kernel builds the kernel again (`--stage`), and the tests run  
  on that one.  

### 10.2 What is trusted for what  

| | that no false law is accepted | that a proved law holds for the running program |  
|---|---|---|  
| the model of the rules | yes | yes |  
| the kernel with its arithmetic on magnitudes, the compiler that built it, the wasm engine it runs on | yes | yes |  
| reader, sugar rules, elaborator, provers, types module | no | no: a statement is shown as it was checked, printed from the term, and a body other than a constant's value runs only with its checked theorem (9.7) |  
| emit; 9.5's translation of loops, assignments and writes; which host operation or layout a `prim` stands for; that a recursion proved to end does end when run | no | yes |  

Every proved law is still run on test values against the compiled program. A prelude function that disagrees with  
the host operation it runs by shows as FAILED beside its Proved.  

### 10.3 Known defects of the rules, accepted  

Three flaws are known for these rules and none touches consistency: equality as checked is not transitive, a term's  
type can change under computing in corner cases, and checking can run forever in corner cases (proof irrelevance  
together with recursion over accessibility). The kernel therefore never relies on transitivity, and the step budget  
turns a loop into "gave up".  

### 10.4 Pitfalls, each with its rule and its test  

| pitfall | the rule that stops it | must be refused |  
|---|---|---|  
| a universe inside itself | `Sort(u)` is a `Sort(u + 1)`; exact level counts; declared level parameters | a definition of type `Type` with value `Type`; a constant at too few levels |  
| impredicativity leaking into data | `imax` collapses at level 0 only | `(A: Type(1)) -> nat` taken as anything but a `Type(2)` |  
| data read out of a proof | elimination into `Prop` only (7.5) | a function from a proof of `A or B` to a bool; a data motive for `exists` |  
| a witness projected out of a proof | the narrowed projection (6.3) | the first field of an `exists` |  
| a field larger than its type | a field's universe is at most the type's (7.3) | `enum Box: Type { box(A: Type) }` |  
| a type in `Sort(u)` taken as data only, or as a proposition only | both sides hold (7.3, 7.5) | a two-case type in `Sort(u)` with a data motive |  
| a type defined through its own negation | strict positivity (7.4) | `enum Bad { bad(f: Bad -> False) }`, and the merely positive `bad(f: (Bad -> Prop) -> Prop)` |  
| nesting where it is not allowed | nested types only in parameters, checked after copying (7) | nesting in an index; nesting under a container that uses its parameter negatively |  
| K without a check | the constructor built from the type must have the value's type (6.4) | a recursor on a proof of another equation computing as if it were `refl` |  
| proof irrelevance on data | the type's sort is checked first (6.5) | `yes == no` by `refl` |  
| eta where there is no structure | structures only (6.5, 7.7) | eta on a recursive or an indexed type |  
| a quotient over a wrong equality | the equality's shape is checked (6.6) | a quotient declared over a type of another shape |  
| arithmetic against the definitions | a shortcut only by its theorems (6.7) | `2 + 2 == 5` by `refl`; a shortcut for a function whose theorems are missing or rest on an axiom |  
| two terms taken for one | caches keyed by the whole term (6.5) | two terms that differ only deep inside |  
| variables that escape | declarations are closed (6.6) | a value with a loose or a free variable |  
| stolen names | names are new; constructors and recursors are made (6.6) | a second `nat.recursor` |  
| one level parameter listed twice | distinct level parameters (6.6) | a definition over `u, u` |  
| a term too large or too deep | the step budget, a depth limit | `2 ^ (2 ^ 64)` compared by `refl` ends as "gave up"; a wasm trap is never an acceptance |  
| a loop as a proof | no recursion in terms; Div is a computation type (9.3) | `law oops: False := loop()` |  
| a raise or a missing case as a proof | every match covers; Fail is a value (9.1, 9.4) | `law oops: False := raise "no"`; a proof by a `match` that skips a case |  
| a run-time check taken for a proof | a check gives its proof inside a failing computation only (9.4) | `law five: 2 + 2 == 5 := check(2 + 2 == 5)` |  
| a type that depends on the world | types mention pure, total terms only (9.1) | `vector(int, read_number())` |  
| a tested law used as a proved one | only Proved laws are theorems (9.6) | a proof citing a law that is Tested |  
| an axiom nobody sees | `axiom` and `assume` are the only doors (10.1) | a prover's result that rests on an axiom the source does not state |  
| a host operation that lies | a host operation is opaque (6.6) | a proof that unfolds `print` |  
| `any` as a back door | the way out of an any is a check; a function taken out of one may not end; an unsafe cast is a computation (3.10) | a pure function turning an `any` into a proof; a pure function calling a function it took out of an `any` |  
| compiled code as evidence | the kernel computes by its rules only (10.1) | a law accepted because the compiled program printed yes |  
| a mistake of the elaborator | every term is checked whole (10.1) | a hand-built declaration with a wrong level, type or conversion |  

Every soundness bug published for a kernel of this family joins the table as one more line.  

A test of this table pins that the program is refused and by which rule, `refused by strict positivity`, never the  
message after it. Five rows  
no program can write: two terms taken for one, variables that escape, an axiom nobody sees, compiled code as  
evidence, a mistake of the elaborator. They are properties of how the kernel is made (6.8), kept by its review and  
by the second opinion, not by a test.  

### 10.5 Risks that are wap's own  

- **Speed.** The kernel is the first large pure program in wap, and every compile runs it. Measured: a small allocation takes 12 ns, a `match` over a dozen cases 16 to 19 ns, a recursion 100,000 deep is  
  fine and one a million deep is not. A value has no identity, `==` on a program's own recursive enum doubles its  
  work with every level, and a map hashes an enum by its case name alone. So a term carries its own hash, terms are  
  compared by `same`, never by `==`, caches are keyed by the hash, and long chains of applications and binders are  
  walked in loops. Terms become interned, each with a number, when the first census asks for it.  
- **Ambiguity.** Overloads, conversions and arguments left out meet in the elaborator. The rule stays wap's: where  
  two readings fit, refuse and name both.  
- **Compile time.** Every fact is built through the kernel. A warm compile of `print "Hello"` on the Mac takes 350 ms in all  
  (scripts/compile-steps.wap measures it):  
  | step | ms |  
  |---|---|  
  | the warm state brought in | 12 |  
  | the rules compiled (types/rules.wap, sugar/, the C function rules) | 56 |  
  | the types module declared, read from types.wasm | 187 |  
  | the program declared | 1 |  
  | typed, the library functions it calls included | 92 |  
  | emitted and encoded | 1 |  
- **The reach of the provers** decides how many laws read Proved. It never blocks a  
  program: an unproved law is Tested, an unproved obligation a check.  
- **Growing in place.** The compiler is written in wap and built from a seed, so each step keeps its own source  
  passing the typer it builds; a step that changes the kernel the seed reads takes the careful path.  

## 11 Milestones  

The pages come first: a form starts with its wiki page (through the interviewer, as every page) with a green test  
file and a red one whose red lines are the work list. Every test gives a wap program to the compiler and checks what  
comes out: a printed value in `test/test_<area>.wap`; a refusal's rule or a command's output in  
`test/wap/test_<area>.wap`. No test looks inside the kernel.  

**L, the prelude in the theory**  

| milestone | what works after it | outcome tests |  
|---|---|---|  
| L1 logic | `False`, `True`, `And`, `Or`, `Not`, `Exists`, `Equal`, `bool`, `Decidable`, as explicit programs | each accepted through the door; `And` swapped and `Equal` turned round by their recursors, shown by `refl` laws |  
| L2 numbers | `nat` with the numbers declaration and the theorems of its shortcuts; `int`; the comparisons | `2 + 2 == 4` by `refl` in the prelude's own `nat`; `axioms of` each of the theorems is empty |  
| L3 data | lists, optional values, pairs; texts as their code points, a text literal as the library's function of a number; `char` | `#"abc" == 3` by `refl`; `"a"` is accepted as a char, `"ab"` is refused by `condition` |  
| L4 effects | the opaque family of computation types, `pure`, `bind`, the effect sets in their one form, `T or Error` | a host operation is declared and `axioms of` it is empty; a proof that uses a computation's value is refused by `effect` |  
| L5 collections | `map` and `set` with their plain carriers, `rational`, `i64` | `half == fraction(2, 4)`; a set equal to itself in another order |  

**P, proving**  

| milestone | what works after it | outcome tests |  
|---|---|---|  
| P1 laws are theorems | a law with a proof term; `wap verify` without Lean: Proved, Tested, FAILED, Assumed; `axioms of` | `double_even` Proved; a wrong proof refused showing the two types that differ; an `assume` shows as Assumed and in `axioms of` |  
| P2 the simple provers | computing, facts in scope, rewriting with proved laws, `by`, `chain` | `law 2 + 2 == 4` Proved; a law proved from two earlier laws |  
| P3 arithmetic | ring identities, linear arithmetic over the whole numbers | the laws of wiki/laws.md: `square(-x) == square(x)` and `twice(x) == 2 * x` Proved; an index proved in range from the loop's bounds leaves no check |  
| P4 induction | along a function's own recursion | `fact(n) > 0` Proved with its helper law |  

**T, one typer grown in place**  

There is one typer: core/analyze is the elaborator. The kernel is the only maker of checked facts (LCF): a checked  
fact is `Checked(term, type)`, made only by the kernel's rule functions, one per row of 6.3, so what analyze writes is  
checked as it is written and no pass checks it again. The kernel checks each declaration whole as analyze finishes it;  
a node's facts are read only once the kernel has accepted their declaration, and a refused declaration's facts are  
never read; the emitter reads those same nodes, so what is checked is what runs. Which steps are open is on the board  
(https://github.com/users/pannous/projects/10).  

### Open: a law names its hypotheses  

The wiki: proof.md:25-28 ("A parameter whose type is a statement is a hypothesis: `h: a <= b` is a proof of `a <= b`  
the law may use", `law widened(a: nat, b: nat, h: a <= b): a <= b + 1`), theory.md:3 (the same law read  
`a ≤ b ⊢ a ≤ b + 1`), law.md:36-45 (`law x > 0 and y > 0 implies x * y > 0` as a lemma of `law fact(n) > 0`, `⇒`  
the same word).  

A hypothesis is a parameter of statement type, and nothing else is.  
1. **verify reads the law's function type.** law_statement takes the hypotheses from the law's own parameters, whose  
   domains core has already made truths, instead of from functions of their own. hypotheses_split's hypothesis half,  
   Given, Split.given, LAW_GIVEN, is_hypothesis, premises, TypedLaw.given and lemma_proved's given all go;  
   proof_apart stays. verify about −35.  
2. **`implies` in a law's statement is a hypothesis.** One rule in verify's front (extensions/law_statements.wap):  
   `law $name($parameters...): If($a, $b, True())` is `law $name($parameters..., ·implied: $a): $b`, its binder a name  
   no program writes (like `_holds`). `a implies b` reaches it as `If(a, b, yes)` (sugar/conditions.wap's implies  
   rule), so every spelling of that meaning, `if a then b else yes` among them, is a hypothesis too. It fires after the  
   short form has made the free names parameters. The run keeps the If as the bool it is. Then  
   `law used(a, h: a < 3): a < 4` and `law smaller(a): a < 3 implies a < 4` state one Π, and the provers meet either  
   as a fact. extension +2, kernel 0: no implies_decided over ·bool_cases, no library word in the kernel.  
   `spec: wiki/law.md` on its commit.  
3. **A hypothesis `a and b` is two.** law.md's lemma has `x > 0 and y > 0` on the left; a backward step on it needs  
   each part as a subgoal. Where proposition_of already reads a bool `and` as And, the facts prover splits an  
   And premise into its two parts. prove +4, if the And premises do not already split.  

### Open: generic dispatch through instances  

A generic definition (`f(x: T)` with a trait word in its body) called on a boxed value takes the value's instance,  
instead of a dispatcher retyped for each boxed type: dispatch.wap's `generic_choices` and `boxed_known` go. The `is`  
chains over the definitions of a word called on an `any` stay, because an `any` is the trait of no words and carries  
no instance. The tests are test_dynamic's, which stay green, and a generic `describe(x: T)` called on mixed boxed values  
picking each type's `area`.  

### Wiki lines without a test  

- universe.md: `[Type(1), Type(2)] == [Sort(2), Sort(3)]` is yes.  
- type.md "Proved or checked": `law up(n: int where it >= 0): n + 1 > 0` and `h(n: int where it >= 0) := g(n + 1)`  
  beside `g(x: int where it > 0) := x` → `wap check` lists nothing.  

### Parked  

- Lists as an enum with a host layout (`enum list<T> { empty; item(first: T, rest: list<T>) }` for the built-in list,  
  the kernel computing `#xs`, `xs#i`, `xs + ys`, `map` by its recursor): until a wiki page states a law over the  
  built-in list. Text literals in laws wait on it, since a text is the list of its code points.  
- A trait carrying laws (section 2): no wiki page states it.  
- Proofs about the world (what a program with IO does) and coinduction are no part of the plan.  

### T8: machine words and exact int  

An `int` is exact: its operations check for overflow and carry a value past i64 into a big int (wap/types/big.wap).  
`i64` and `i32` are the wrapping words (wap/types/words.wap), and what the host's rows compute on them is stated by  
axioms beside each row, so a law over words proves modulo 2^64. `wap fast` builds every int as a wrapping i64.  

**Fast values flow.** A value of a fast type stays fast wherever it goes. The fast types are i64, i32 and byte, and a  
value has one when it is declared so, read from a field so declared, or returned by a function whose result is  
declared so (a graphics library's coordinates, say). It stays fast through untyped locals, globals and loop variables.  
A plain int stays exact. Mixing a fast value with a plain int never makes the result fast without the program saying so: the result is  
an exact int, or the program converts with `as i64`. Only a whole literal takes the fast type of the value beside it,  
since a numeral has the type its place wants. Strong contagion is not adopted: under it, warp's `24!` wrapped to  
a wrong value. Laws over fast values speak of wrapping arithmetic.  

### Features and the tests that show them  

| feature | rule | the test that shows it |  
|---|---|---|  
| 1 dependent types | 6.3 | a function type whose result names its argument; `dot` refusing two lengths |  
| 2 inductive, mutual, nested | 7 | `Even` with `Odd`; `Tree` under `list`; the bad ones refused |  
| 3 propositions: impredicative, proof-irrelevant, extensional | 6.3, 6.5, 6.6 | `(A: Prop) -> A` is a `Prop`; two proofs equal by `refl`; `proposition_extensionality` in the axiom report of what uses it |  
| 4 data: predicative, non-cumulative | 6.2, 6.3 | `(A: Type) -> A` is a `Type(1)`; a `Type` value where a `Type(1)` is declared is refused |  
| 5 quotients | 6.4, 6.6 | `lift` on `quotient.of` computes; `half == fraction(2, 4)` |  
| 6 function extensionality | none: it is a theorem | proved in the prelude, resting on `quotient_sound` only |  
| 7 eta for functions and products | 6.5 | `P(x => f(x))` where `P(f)` is wanted; `p == Pair(p.first, p.second)` by `refl` |  
| 8 universe polymorphism | 6.2, 6.6 | `identity` at three levels; a wrong level count refused |  
| 9 consistency | 9, 10 | every line of 10.4 refused; the second opinion |  

## 13 Decisions  

Decided by the user:  
- **A small language first**: the theory may cut wap's language drastically where that serves it; parked forms  
  keep their wiki text and red tests, and come back later, on demand, as rewrites to the small core.  
- A name can be given a value of another type; from there on it holds that type, and where two paths meet, their  
  union. A name declared with `let`, `const` or a written type keeps its type (9.5).  
- The theory's refusal tests are exempt from "no refusal tests": they pin `refused by <rule>`, never the message.  
- **Classical logic** holds without a `use`: excluded middle and choice are axioms beside  
  `proposition_extensionality` and `quotient_sound`, every report names them, and `use constructive` refuses a proof  
  resting on excluded middle or choice. A condition of an `if` must be decidable either way.  
- **An obligation nobody proved** is checked when the program runs, is listed by `wap check`, and gives the function  
  the effect Fail; a proof and `--strict` refuse instead (3.9).  
- **`==`** is the type's own test. The derived test (enums, classes, lists, texts, whole numbers) is proved to be  
  equality, so laws rewrite with it; a class's own `equals` and the floats' `==` stay tests; a type is a quotient  
  only where `quotient(…)` is written (3.5, 3.6).  
- **`extends`** makes a closed sum: a place typed by the parent holds the class or any of its extensions, a value of  
  an extension converts into that sum (never down to the parent's fields alone, which would be a second path), and  
  the method is picked by the case when the program runs (3.10). A hierarchy is closed where it is compiled; a  
  function over the parent is elaborated again for each program's hierarchy.  
- **What a type holds**: unlike types join to their union, not to `any`; `T?` is T or ø and no longer also an Error,  
  which is `T or Error` (9.1).  
- **`f == g` between two functions** says they give equal results for every argument. It is a statement, decided  
  when the program is compiled: in a law it is equality of functions, proved by the provers (computing, the normal  
  form of polynomials, every value of a small domain, induction); as a condition it is answered with a proof or a  
  counterexample, and refused where the compiler finds neither. Function values known only when the program runs  
  are refused. It is the rule of every condition that cannot be decided.  
- **`===`** is the strict test the compiler writes for a type, field by field: no conversion before it  
  (`3 === 3.0` is no) and no `equals` of the program in it. It is refused on a quotient and on functions, and is  
  never the identity of two objects.  
- **`int`** is the whole numbers, unbounded and exact; the proofs see only that. Its storage is picked by context:  
  i32 or i64 where the value provably fits, a big number where it might not (T8). `nat` is `int where it >= 0`.  
  `i32` and `i64` are the wrapping machine words, written only where wrapping is wanted.  
- **A numeral** where no type is wanted is an `int`; `nat` only where a `nat` is wanted. `0 - 3` is -3 everywhere.  
- **A count minus a count**: `#xs - 1` is -1 on an empty list.  
- **A leading annotation** (`@runs …`) belongs to the whole phrase it leads, operated code and enums included.  
- **One typer.** core/analyze is the elaborator. There is no second typer beside it, and no merge of  
  two libraries. The census and the seed guard each step.  
- **The kernel is the only maker of checked facts** (LCF). The elaborator builds its results only through it, so no  
  pass checks them again; the facts the stages write on nodes are those checked facts.  
- **Unbounded counts live in the kernel for exact laws; none in core.** A kernel count below 2^63 is an i64, one  
  at or past it a `Large` (kernel/magnitude.wap); the compiler builds with `wap fast` and holds none.  
- **The provers, the second opinion and the arithmetic proofs** live in wap/prove, which only `wap check` and  
  proofs load.  
- **Size.** About 17,000 lines for the whole compiler is a ballpark, not a gate (5.3): "If someone needs more, give  
  him more." Only a jump far above the ballpark goes to the interviewer.  
- **`i64` is the integers modulo 2^64**, as Lean's `Int64`.  
  Laws that hold modulo 2^64 (commutativity, associativity) prove on `i64`; laws that assume no overflow  
  (`a + 1 > a`) are refused there. The compiler builds with `wap fast` (every int a wrapping i64, no checks), so its  
  build holds no big numbers.  
- **Conditions lifted out of recursive types** are cut: the refusal names the fix.  
- **A checked library carried once, trusted as built.** A compiled library carries its declarations as the kernel  
  accepted them when the library was built, with their erased bodies; templates, rules and class hierarchies still  
  travel as source. The library's reader joins the trust base.  
- **The emitter decides nothing it can be told.**  
- **Native builds**, in the user's words: "use the full packet on demand and the small version whenever possible,  
  consider adding the universal conversion mechanisms where needed". `wap build` makes the small executable (wasm2c,  
  values in the memory) when the program fits that layout, and an executable running the program's .cwasm by  
  wasmtime when it needs the full language. Fitting is the memory layout's own refusal: the build tries the small  
  layout and takes the full one where that refuses. The memory layout keeps the forms it has; new forms are  
  emitted for the GC layout only. A conversion between the layouts is written once, generally, where a value  
  crosses from one to the other, and only when a program needs it.  
- **Both value layouts stay**; no spike, and the driver keeps the memory layout.  
- **One test command against a baseline**: the tests' known reds are listed once, and a run reports only what  
  changed against them.  

Open, with the recommendation first and its cost in core; with the user through the interviewer:  

1. **Words**, each an alias question: `Prop`, `Type`, `Sort`; `where` for a subset type; `quotient`, `lift`;  
   `refl`; `axiom`, `assume`; `by`, `chain`; `decreasing`; the axioms' names. Settled on the wiki pages.  

Decided by the plan, for the user to overrule: the rules are those of Lean 4's kernel with the four departures of  
section 6, known flaws included (10.3), because that is the rule set with a model and with independent checkers to  
test against. An own variant, say without large elimination for accessibility, would be decidable and would have  
neither.  

## 15 Modules without source  

The goal: a compiled module ships without its source, its types entirely in the wasm,  
and the seed runs with no .wap file beside it.  

What a module reads back from source today:  
- its wap section is wap text: the module's files with the definitions it compiled cut out (extensions/wasm/modules.wap  
  header_source, kept_lines), parsed again by every use (wasm_source, through core/pipeline.wap source_of and  
  notation_of);  
- each export's name is a header line, `add(a: int, b: int = 1) → int`, parsed into a foreign definition  
  (foreign_definition);  
- the files it uses travel as text in sections of their own, `types.wasm/host.wap` (carried_files, part_source);  
- the seed folder holds the types module's sources, the kernel, the extensions' rule files and lib/ as .wap  
  (scripts/lib/wap-beside.sh WAP_BESIDE), read where no warm state covers them, and lib/'s modules on every `use`.  

What it carries in their place: the code as read, never text. The warm state (extensions/warm.wap) already holds  
every file the compiler reads before a program operated once, packed (extensions/packed.wap), and a compile takes a  
file from it with no parse: core/pipeline.wap operated_once finds the file in `language.operated` and reads nothing.  
A module's wap section becomes that same thing for its own files: one packed list of file entries, each the file's  
operated code (its rules, records, enums, the bodies that travel along: generic and inlinable functions), its words  
and its declared code, its exports' declarations as declared code built from their signatures, and one entry for  
each file it carries. The header line stays as the export's name for other languages and the dispatcher; wap itself  
reads the entry.  

| step | what works after it | core | extension | outcome lines |  
|---|---|---|---|---|  
| M1 packed section | a `use "m.wasm"` brings m's entries in operated, as the warm state brings the compiler's own files: no reader, no shape rules, no header parse on it; header_source, kept_lines, carried_files, part_source and foreign_definition's parse go | +3 (pipeline.wap: a file's reader may bring it operated) | about −70, +30 (warm.wap's file_entry, shared) | a program using a module whose .wap files are deleted after its build runs and prints as before; a carried file's rule works in the program |  
| M3 kernel terms | the entries hold the declarations as the kernel accepted them: signatures and records as kernel terms, the bodies of pure definitions erased; the compiler's warm state is the types module's own section, so warm.wap goes | 0 | −100 (warm.wap), +60 (T5g's reader) | T5g's line |  

Messages: a refusal inside a module's code quotes it as the compiler holds it (core/errors.wap quoted, which already  
does so for code no file holds), with the module's file and line, which the places in the entry keep.  

Cost: +3 core in all, the extension about −80 net; the seed folder smaller by the sources. M3 needs M1.  

The wiki: wiki/wasm-representation.md:39, old: "Format: The wap section is a header file in wap format, plain wap  
text: the module's rules, enums and the bodies that travel as source. Its exports' declarations need no lines there,  
since each export's name is its header line, `add(a: int, b: int = 1) → int`. The reader then runs the normal reader  
and declare stages on it. That needs no new binary format and no second schema, and reading a .wasm reuses about 90%  
of reading a .wap". New: "Format: the wap section holds the module's code as the compiler read it: its rules, enums,  
records, declarations and the bodies that travel along, already read and declared, in wap's packed notation. A use  
reads no source and parses nothing, so a module needs no source beside it. Each export's name stays its header line,  
`add(a: int, b: int = 1) → int`, for other languages and the dispatcher." Line 32, "Generic or inlinable functions as  
source", reads "Generic or inlinable functions, their bodies read: … its body goes along and the importer compiles a  
copy for its own types".  

Open for the user: section 13 lets templates, rules and class hierarchies "still travel as source";  
this plan carries them read, as packed code. Recommended: packed, since the warm state shows it works and it is what  
lets a module ship without source.  

## Sources  

- The feature list: the Lean language reference, "The Type System".  
- The model: Mario Carneiro, "The Type Theory of Lean" (2019).  
- The practices adopted: Lean 4's kernel for the rules; its elaborator for arguments left out, conversions, `match`  
  and recursion compiled to recursors, and `do` blocks compiled to terms; its opaque constants and its IO type for  
  effects.  
- The architecture audits notes/audit/2026-11-25-2.md and 2026-11-25-3.md ("What the plan misses").  
- In wap: wiki/type.md, alias.md, char.md, enum.md, variant.md, trait.md, effects.md, laws.md, Footguns.md;  
  wap/compiler.wap; wap/kernel/forms.wap; wap/core/analyze/.  
