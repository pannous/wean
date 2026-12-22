prelude
set_option doc.verso true
/-!
# A header with `code` and *bold*

-/
/-- # A header with `code` and *bold*
 -/
axiom x : a
/-!
A paragraph with _emphasis_, *strong _inner_ text*, `` a ` tick ``, and a
second line {name}`Nat.succ`, {lean (type := "Nat → Nat") +check -x 3}`f`.

-/
/-- A paragraph with _emphasis_, *strong _inner_ text*, `` a ` tick ``, and a
second line {name}`Nat.succ`, {lean (type := "Nat → Nat") +check -x 3}`f`.
 -/
axiom x : a
/-!
**strong _inner_ text**

-/
/-- **strong _inner_ text**
 -/
axiom x : a
/-!
__one *two `three`* four__

-/
/-- __one *two `three`* four__
 -/
axiom x : a
/-!
__one `three`__

-/
/-- __one `three`__
 -/
axiom x : a
/-!
## Lists

* first *item*
  goes on
* second

  with a block
  1. nested
  2. more
     - deeper
- dash

12) twelve
13) thirteen

-/
/-- ## Lists

* first *item*
  goes on
* second

  with a block
  1. nested
  2. more
     - deeper
- dash

12) twelve
13) thirteen
 -/
axiom x : a
/-!
: term

  What it says.

: other

  More.

-/
/-- : term

  What it says.

: other

  More.
 -/
axiom x : a
/-!
> quoted
  text

-/
/-- > quoted
  text
 -/
axiom x : a
/-!
```lean (name := out) +error
  def x := 1

    y
```

-/
/-- ```lean (name := out) +error
  def x := 1

    y
```
 -/
axiom x : a
/-!
```
"q" \ t	ab
```

After.

-/
/-- ```
"q" \ t	ab
```

After.
 -/
axiom x : a
/-!
:::note "title"
Inside.

* a
:::

-/
/-- :::note "title"
Inside.

* a
:::
 -/
axiom x : a
/-!
::::outer a b := "x\n y"
:::inner
Text
:::
::::

-/
/-- ::::outer a b := "x\n y"
:::inner
Text
:::
::::
 -/
axiom x : a
/-!
![alt text](picture.png) and [a *link*](https://lean-lang.org) or [this][ref]

-/
/-- ![alt text](picture.png) and [a *link*](https://lean-lang.org) or [this][ref]
 -/
axiom x : a
/-!
A note [^note] here.

-/
/-- A note [^note] here.
 -/
axiom x : a
/-!
Math $`x^2` and $$`\int`, an escape \* and 5 \< 6 "quoted" cost $5 $$ !

-/
/-- Math $`x^2` and $$`\int`, an escape \* and 5 \< 6 "quoted" cost $5 $$ !
 -/
axiom x : a
/-!
[ref]: https://example.org/a b

-/
/-- [ref]: https://example.org/a b
 -/
axiom x : a
/-!
[^note]: The *note*.

-/
/-- [^note]: The *note*.
 -/
axiom x : a
/-!
{command arg := 5}

-/
/-- {command arg := 5}
 -/
axiom x : a
/-!
{command arg := 5} more

-/
/-- {command arg := 5} more
 -/
axiom x : a
/-!
{ref "x"}[some *text*] and {a}_b_ {b}[] é λ → {c}`λ`

-/
/-- {ref "x"}[some *text*] and {a}_b_ {b}[] é λ → {c}`λ`
 -/
axiom x : a
/-!
%%%
tag := "x"
number := false
%%%

# After

-/
/-- %%%
tag := "x"
number := false
%%%

# After
 -/
axiom x : a
/-!
#not a header

-/
/-- #not a header
 -/
axiom x : a
/-!
text * star

-/
/-- text * star
 -/
axiom x : a
/-!
a_b

-/
/-- a_b
 -/
axiom x : a
/-!
[x]

-/
/-- [x]
 -/
axiom x : a
/-!
Trailing backslash \\

-/
/-- Trailing backslash \\
 -/
axiom x : a
/-!
   leading

   indented

-/
/--    leading

   indented
 -/
axiom x : a
/-!
* a

* b


para

-/
/-- * a

* b


para
 -/
axiom x : a
/-!
1. a
* b
-/
/-- 1. a
* b -/
axiom x : a
axiom a : Type

/-- One line {name}`a`. -/
axiom b : a

  /--
  Indented.
  # Header
  ```
  code
  ```
  -/
  axiom c : a

/-- broken *bold
-/
axiom d : a

/-- `open
next` and ` x ` and ` ` -/
axiom e : a
/---/
axiom f : a
/-- -/
axiom g : a

/-- * not a list?
# no header
-/
axiom h : a
