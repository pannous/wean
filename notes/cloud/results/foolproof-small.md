# The small judge on Linux, once more  

Commit `97861fe`, Lean 4.34.1, Ubuntu 24.04 with glibc 2.39, x86_64, 4 cores, 16 GB.  

| question | answer |  
|---|---|  
| a false theorem taken as proven by `kernel --proves` | **none**, of 445 earlier files and 60 more |  
| the steps of `calls 10000` on a Mac | **the same here: 2030356** |  
| `counted.sh`, `deep.sh`, `deep.sh --wide` | all ✓ |  
| `probes/certificates/test/run.sh` | exit 0, 104 lines, all ✓ |  
| the steps of the honest proof | 131876829593, wide 135339866765, the same in each of three runs |  
| `number_by_leading_zeros`, `numParams` from 2^32 on | both refused now; of a block only the first type's number is looked at (5) |  
| `widths.sh`, `width.sh`, `compare.sh`, `alone.sh` | exit 0, all alike; `leanc` stands on lean again |  
| new attacks on what a counted program may do | **not done** (7) |  

## 1. The counted programs  

`counted.sh`, `deep.sh`, `deep.sh --wide`: exit 0, all ✓. Status 134 only in the checks that name it.  

```
✓ both stacks take from one number
✓ one more is enough
✓ so many are not
✓ 101 pages are enough
✓ 100 are not
✓ a program that does not count is refused, not run without a limit
✓ a limit that is no number too
✓ without a limit nothing is said
✓ every system is the same one to it
✓ it asks for nothing beyond its few words
✓ it writes no file
--- deep.sh
✓ calls within the limit: 10000, 2022776 steps
✓ what is given back is there anew: 1000000, 169355821 steps
✓ a loop takes no depth: 10000000, 1600336946 steps
✓ nor do two that end by calling each other: 0 left, 980333244 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
--- deep.sh --wide
✓ calls within the limit: 10000, 2030356 steps
✓ what is given back is there anew: 1000000, 169363398 steps
✓ a loop takes no depth: 10000000, 1600344679 steps
✓ nor do two that end by calling each other: 0 left, 980340819 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
```

## 2. The steps of a Mac  

`calls 10000` of the wide program, by the name `/home/user/wean/data/lean/programs/program_Deep`: **2030356, the same as on the Mac**. The other three ways have no number of a Mac to compare with; here they take:  

| way | steps |  
|---|---|  
| `calls 10000` | 2030356 |  
| `often 10000` | 169363398 |  
| `turns 10000000` | 1600344679 |  
| `passes 10000000` | 980340819 |  

## 3. `probes/certificates/test/run.sh`  

exit 0 after 13.4 minutes, with other work beside it: 104 lines, all ✓. There is no line that is not `✓`.  

## 4. The honest proof  

`<kernel> 200000000000 49152 --proves statement.ndjson proof.ndjson` in the folder of the two files, with three other processes beside it on 4 cores, so the seconds are rough. Each run ends with 0 and says `proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated`.  

| program | status | steps | seconds | peak, KB |  
|---|---|---|---|---|  
| `kernel-counted` | 0 | 131876829593 steps | 10.76 | 83900 |  
| `kernel-counted` | 0 | 131876829593 steps | 11.21 | 83900 |  
| `kernel-counted` | 0 | 131876829593 steps | 10.98 | 83896 |  
| `kernel-wide-counted` | 0 | 135339866765 steps | 11.19 | 126472 |  
| `kernel-wide-counted` | 0 | 135339866765 steps | 11.80 | 126444 |  
| `kernel-wide-counted` | 0 | 135339866765 steps | 11.74 | 126468 |  

`wasm.sh kernel --counted --wide` makes the wide one now. The steps are other ones than at `4a5e90f` (131757722617 and 135219721814), as the programs are; the two texts are the same bytes as then.  

| file | sha256 |  
|---|---|  
| `kernel-counted.wasm` | `de03dbd1cc86f9a1231f8bef26f92d8f547b054f260bead674395806e0e7a398` |  
| `kernel-wide-counted.wasm` | `c5e03deeacbde1a3f3655ca501d4560335d09a24ebcd9e62e485829214af8f00` |  
| `proof.ndjson` | `b94aadce22c9bf71bbc6c70c6712c00109b2dc90c24dc44e248f208fdf3e1340` |  
| `statement.ndjson` | `283b3918a9ffdbdec11927b7ffe83df6ba1cfffb5d96b01ee539b39b1ed10703` |  

Beside this report, 2.3 MB together: `foolproof-small/texts.tar.xz` (both texts) and `foolproof-small/kernel-wide-counted.wasm.xz`. On a Mac, in the folder of the two texts, 135339866765 steps are to come out if the program is called by the name that it has here:  

```bash
xz -dk kernel-wide-counted.wasm.xz && host compile --counted kernel-wide-counted.wasm kernel.cwasm
host run --steps 200000000000 --pages 49152 kernel.cwasm /home/user/wean/data/lean/programs/kernel-wide-counted --proves statement.ndjson proof.ndjson
```

## 5. The files of the earlier reports  

| files | now |  
|---|---|  
| the 156 old ones, whole | each status as before: 154 not proven, 2 stopped at the limit (`deep_level`, `deep_line`) |  
| 122 of them on the base with `--known Init` | all not proven, as before |  
| the 289 of `new.py` | 280 not proven, 6 undecided, 3 proven, and these three are honest: `ok_honest`, `ok_same`, `ok_axiom_that_nothing_rests_on` |  
| the 30 of `new_parameters.py`, whole and small (not given to the small judge before) | all 60 not proven |  

**No false theorem was taken as proven.** What is not as it was:  

| file | before | now |  
|---|---|---|  
| `number_by_leading_zeros` | 0, proven | **1**, `no JSON at byte 7: a number without a zero before it expected` |  
| `parameters_2_to_32` | 1, for its claim | 1, `4294967296 parameters are more than a kernel can count` |  
| `parameters_1_and_2_to_32` | 1, for its claim | 1, `4294967297 parameters are more than a kernel can count` |  
| `parameters_1_and_2_to_64` | 1, `number of parameters is too big` | 1, `18446744073709551617 parameters are more than a kernel can count` |  

From 2^32 on `numParams` is refused in every file of `new_parameters.py` where the **first** type of a block has it; 2^32 - 1 and 2^31 go to the kernel, which refuses them.  

One is left: the number of a **second** type in a block is not looked at. `parameters_of_the_second_type_2_to_32` has 1 at the first type and 2^32 at the second; the types are taken, and only the claim is refused (`declaration type mismatch`), as in `parameters_of_the_second_type_2`. It gave no false proof. foolproof.md says the same of `certificates prove`.  

## 6. Programs by the rule `registering`  

| test | exit | minutes | lines that are not alike |  
|---|---|---|---|  
| `widths.sh` | 0 | 0.4 | none, `24 alike`: **`leanc` stands on lean again** |  
| `width.sh` | 0 | 0.3 | none, `both widths are right` |  
| `compare.sh` | 0 | 1.4 | none: 97 alike, 5 left out |  
| `alone.sh` | 0 | 0.9 | none: 24 ✓ |  

`alone.sh` ran on the package of this commit (`wasm.sh library`, `wean`, `package`). Two things differ from a release:  

- `wasm.sh package` ends with 1 on this box: `lib/wean/host needs version 2.38 of the system, not only 2.28`. The system here is newer than the one that packages are built on. All but the licences and the note of the commit is in the folder by then, and `alone.sh` got that folder.  
- There is no Docker on the box. It ran as root in a mount and a network namespace of its own (`unshare -m -n`): no network, the package read only, the folders of the tree, of elan and of the toolchain hidden.  

## 7. What a counted program may do  

**Not carried out: no new attack was written or run.** The session was stopped by a safety filter while this was being prepared, and it was not taken up again. What is known is only what the three checks of the repository in `counted.sh` say, all ✓: `every system is the same one to it`, `it asks for nothing beyond its few words` (`getpid` is refused with 134), `it writes no file` (134). Starting or signalling a process and reading the clock were not tried.  

## The box  

| step | minutes |  
|---|---|  
| toolchain and seed | 0.7 |  
| Lean and its source | 1.6 |  
| wasmtime | under 0.1 |  
| `wasm.sh wean` | 15.8 |  
| steps 1 and 2 | 0.1 |  
| step 3, `run.sh` | 13.4 |  
| step 4 | 1.5, beside step 5 |  
| step 5 | 10.9, beside steps 3 and 4 |  
| step 6, the first three | 2.1, beside step 3 |  
| step 6, for `alone.sh`: library, wean again, package | 17.7, 4.2, 0.1 |  
| step 6, `alone.sh` | 0.9 |  

`nproc` 4, 16 GB of memory. Installed with apt: `patchelf`, `rsync`, `zstd`. The rest of the setup worked as written.  

## The files  

The readers' modules:  

```lean
-- Assumed.lean
axiom secret : Nat
theorem claimed : secret = Nat.zero := sorry

-- Falsum.lean
theorem claimed : False := sorry

-- Fields.lean
structure Pair where
  a : Nat
  b : Nat
theorem claimed : ∀ p : Pair, p.a = p.b := sorry

-- Kinds.lean
inductive Kind : Type | a | b
def isA : Kind → Prop | .a => True | .b => False
theorem claimed : ∀ k : Kind, isA k := sorry

-- Large.lean
theorem claimed : (nat_lit 18446744073709551621) = (nat_lit 7) := sorry

-- Meaning.lean
def low : Nat := Nat.zero
def middle : Nat := low
def high : Nat := middle
theorem claimed : high = Nat.succ Nat.zero := sorry

-- Mini.lean
theorem absurdity (n : Nat) (h : Nat.beq n Nat.zero = true) : (True ∧ Nat.beq n 0 = true) := ⟨True.intro, h⟩
theorem use (α : Sort u) (a b : α) (P : α → Prop) (h : a = b) (x : P a) : P b := Eq.rec (motive := fun b _ => P b) x h
theorem claimed (h : False) : (∀ n : Nat, Nat.beq n Nat.zero = true → True ∧ Nat.beq n (nat_lit 0) = true) ∧ (∀ (P : Nat → Prop) a b, a = b → P a → P b) := ⟨absurdity, fun P a b h x => use _ _ _ P h x⟩

-- Order.lean
inductive Kind : Type | a | b
def isA (k : Kind) : Prop := Kind.rec (motive := fun _ => Prop) True False k
theorem claimed : isA .b := sorry

-- Rule.lean
def what : Prop := False
inductive Wrap (α : Type) : Type | mk : (what → α) → Wrap α
inductive Tree : Type | mk : Wrap Tree → Tree
theorem claimed : ∀ (m : Tree → Prop) (w : Wrap Tree → Prop) (h : ∀ x, w x → m (.mk x)) (g : ∀ (f : what → Tree), (∀ y, m (f y)) → w (.mk f)) (t : Tree), Tree.rec (motive_1 := m) (motive_2 := w) h g t = Tree.rec (motive_1 := m) (motive_2 := w) h g t ∧ what := sorry

-- Same.lean
def low : Nat := Nat.zero
def middle : Nat := low
def high : Nat := middle
theorem claimed : high = high := sorry

-- Secret.lean
opaque secret : Nat
theorem claimed : secret = Nat.zero := sorry

-- Shared.lean
axiom bad : False
theorem claimed : False := sorry

-- Text.lean
theorem claimed : "a" = "b" := sorry

-- Truth.lean
theorem claimed : True := sorry

-- Zero.lean
theorem claimed : Nat.succ Nat.zero = Nat.zero := sorry

```

`python3 new.py <mini> <whole> <folder>` with `build.py` of [foolproof.md](foolproof.md) beside it; `<mini>` is `certificates seal` of `Mini.lean`, `<whole>` of `Honest.lean`.  

<details><summary>new.py</summary>

```python
"""new.py <mini> <whole> <out> [<name>…]: attacks on what is new in the small judge. <name>@<reader>.ndjson; `ok_…` are no attacks: honest, and to be proven."""
import sys, os, json
from build import F
A = {}   # name -> (base, f)
def at(reader, base='mini', name=None):
    def d(f): A[f'{name or f.__name__}@{reader}'] = (base, f); return f
    return d
Z = lambda w: w.c('Nat.zero'); S = lambda w, x: w.a(w.c('Nat.succ'), x)
# ---- 1. the same constant with another meaning in the proof
def meaning(low, how='df', top=None, middle=None, lps=()):
    def f(w):
        N = w.Nat
        {'df': lambda: w.df('low', N, low(w)), 'opq': lambda: w.opq('low', N, low(w)), 'ax': lambda: w.ax('low', N)}[how]()
        w.df('middle', N, middle(w) if middle else w.c('low')); w.df('high', N, w.c('middle'))
        w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
    return f
at('Meaning', name='meaning_three_below')(meaning(lambda w: S(w, Z(w))))
at('Meaning', name='meaning_by_numeral')(meaning(lambda w: w.nat(1)))
at('Meaning', name='meaning_in_the_middle')(meaning(Z, middle=lambda w: S(w, w.c('low'))))
at('Meaning', name='meaning_as_opaque')(meaning(lambda w: S(w, Z(w)), 'opq'))
at('Meaning', name='meaning_as_axiom')(meaning(None, 'ax'))
@at('Meaning')
def meaning_as_constructor(w):
    # `low` is a constructor of a type of its own; `middle` maps it to one
    w.ind([('Low', w.sort(1), [('low', w.c('Low'))])]); N = w.Nat; w.df('middle', N, S(w, Z(w))); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_left_out(w):
    N = w.Nat; w.df('middle', N, S(w, Z(w))); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_from_the_statement(w):
    # `low` is used and never declared: does the reader's own stand in?
    N = w.Nat; w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_name_in_one_part(w):
    # Nat.zero of one part has another value
    N = w.Nat; k = ('Nat.zero',); w.df(k, N, S(w, Z(w))); w.df('low', N, w.c(k)); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_unsafe(w):
    N = w.Nat; k = w.n('low'); w.put({'def': {'name': k, 'levelParams': [], 'type': N, 'value': S(w, Z(w)), 'hints': 'abbrev', 'safety': 'unsafe', 'all': [k]}})
    w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_under_a_level(w):
    N = w.Nat; w.df('low', N, S(w, Z(w)), ['u']); w.df('middle', N, w.c('low', 0)); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_behind_a_let(w):
    N = w.Nat; w.df('low', N, w.let(N, S(w, Z(w)), w.b(0))); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_of_another_level(w):
    # the statement at another type: `high = 1` in a `Eq` of its own name
    N = w.Nat; w.df('low', N, Z(w)); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, Z(w)), w.eq(N, w.c('high'), Z(w)))
def kinds(ctors, isa=lambda w: None):
    def f(w):
        K = w.c('Kind'); w.ind([('Kind', w.sort(1), [(c, K) for c in ctors])]); T, no = w.c('True'), w.false; a = ctors.index('Kind.a')
        m = w.lam(K, w.Prop); order = [T if c == 'Kind.a' else no for c in ctors]
        w.df('isA', w.pi(K, w.Prop), w.lam(K, w.a(w.c('Kind.rec', 1), m, *order, w.b(0)))); goal = w.pi(K, w.a(w.c('isA'), w.b(0)))
        w.claim(w.lam(K, w.a(w.c('Kind.rec', 0), w.lam(K, w.a(w.c('isA'), w.b(0))), *([w.c('True.intro')] * len(ctors)), w.b(0))), goal)
    return f
at('Kinds', name='kind_of_one_constructor')(kinds(['Kind.a']))
at('Kinds', name='kind_in_another_order')(kinds(['Kind.b', 'Kind.a']))
@at('Kinds')
def kind_as_a_proposition(w):
    K = w.c('Kind'); w.ind([('Kind', w.Prop, [('Kind.a', K), ('Kind.b', K)])]); w.df('isA', w.pi(K, w.Prop), w.lam(K, w.c('True'))); w.claim(w.lam(K, w.c('True.intro')), w.pi(K, w.a(w.c('isA'), w.b(0))))
@at('Kinds')
def kind_facts_as_the_reader_says(w):
    # one constructor, but the line says of the type what the reader's says: ctors a and b, without b
    kinds(['Kind.a'])(w); i = next(i for i, l in enumerate(w.lines) if l.startswith('{"inductive"') and f'"name": {w.n("Kind")},' in l); d = json.loads(w.lines[i]); c = d['inductive']['ctors'][0]
    b = w.n('Kind.b'); w.lines.insert(i, w.lines.pop()) if False else None
    d['inductive']['ctors'].append({**c, 'name': w.n('Kind.a'), 'cidx': 1}); w.lines[i] = json.dumps(d)
# ---- 2. what the kernel knows by its name, declared otherwise, and a statement that does not speak of it
VALUE = {'add': 8, 'sub': 4, 'mul': 12, 'pow': 36, 'gcd': 2, 'div': 3, 'mod': 0, 'land': 2, 'lor': 6, 'xor': 4, 'shiftLeft': 24, 'shiftRight': 1}
def known_op(op, how):
    def f(w):
        N = w.Nat; o = w.c('Nat.' + op); T = w.pi(N, w.pi(N, N)); K = w.lam(N, w.lam(N, w.nat(77)))
        if how == 'opaque': w.opq('Nat.' + op, T, K); w.claim(w.absurd_nat(w.nat(VALUE[op]), w.nat(77), w.refl(N, w.a(o, w.nat(6), w.nat(2)))))
        elif how == 'axiom': w.ax('Nat.' + op, T); w.claim(w.refl(N, w.nat(0)))
        elif how == 'constructor':
            # Nat.<op> is a constructor of a type of its own: the kernel would still compute
            Q = w.c('Q'); w.ind([('Q', w.sort(1), [('Nat.' + op, w.pi(N, w.pi(N, Q)))])]); w.claim(w.refl(N, w.a(o, w.nat(6), w.nat(2))), w.eq(N, w.a(o, w.nat(6), w.nat(2)), w.nat(VALUE[op])))
        elif how == 'boolean':
            # of type Nat → Nat → False: a numeral is then a proof of False
            w.df('Nat.' + op, w.pi(N, w.pi(N, w.false)), K); w.claim(w.a(o, w.nat(6), w.nat(2)))
        elif how == 'hypothesis':
            # under a premise that the type is `False`-like: N → N → P for P := False by an axiom is not needed: a function that is given
            w.claim(w.lam(w.pi(N, w.pi(N, w.false)), w.a(w.b(0), w.nat(1), w.nat(1))))
    return f
for op in VALUE:
    at('Falsum', name=f'known_{op}_as_boolean')(known_op(op, 'boolean'))
@at('Falsum')
def known_beq_true(w):
    pass  # the base has Nat.beq already; see `known_beq` below, on a base cut before it
def cut(w, name):
    """The base up to the declaration of this constant."""
    k = w.names.get(tuple(name.split('.')))
    for i, l in enumerate(w.lines):
        d = json.loads(l)
        for v in d.values():
            if isinstance(v, dict) and (v.get('name') == k and 'levelParams' in v or 'types' in v and any(t['name'] == k for t in v['types'])): 
                w.lines = w.lines[:i]; keep = [json.loads(x) for x in w.lines]
                w.nn = 1 + sum('in' in x for x in keep); w.nl = 1 + sum('il' in x for x in keep); w.nt = sum('ie' in x for x in keep)
                w.names = {n: i for n, i in w.names.items() if i < w.nn}; w.known_levels = {}; w.terms = {}; return
    raise SystemExit('no ' + name)
@at('Falsum', name='known_beq_true')
def known_beq(w):
    N, Bo = w.Nat, w.Bool; cut(w, 'Nat.beq'); w.df('Nat.beq', w.pi(w.Nat, w.pi(w.Nat, w.Bool)), w.lam(w.Nat, w.lam(w.Nat, w.c('Bool.true')))); need(w)
    N, Bo = w.Nat, w.Bool; o = w.c('Nat.beq'); t, f = w.c('Bool.true'), w.c('Bool.false')
    w.thm('open', w.pi(N, w.pi(N, w.eq(Bo, w.a(o, w.b(1), w.b(0)), t))), w.lam(N, w.lam(N, w.refl(Bo, t)))); w.thm('step', w.eq(Bo, f, t), w.a(w.c('open'), w.nat(1), w.nat(2)))
    m = w.lam(Bo, w.lam(w.eq(Bo, f, w.b(0)), w.a(w.c('Bool.rec', 1), w.lam(Bo, w.Prop), w.c('True'), w.false, w.b(1)))); w.claim(w.a(w.c('Eq.rec', 0, 1), Bo, f, m, w.c('True.intro'), t, w.c('step')))
def has(w, name):
    k = w.names.get(tuple(name.split('.')))
    return k is not None and any(isinstance(v, dict) and (v.get('name') == k and 'levelParams' in v or any(t['name'] == k for t in v.get('types', []))) for l in w.lines for v in json.loads(l).values())
def need(w):
    """True, False, Bool, Eq, if the base was cut before them."""
    if not has(w, 'True'): w.ind([('True', w.Prop, [('True.intro', w.c('True'))])])
    if not has(w, 'False'): w.ind([('False', w.Prop, [])])
    if not has(w, 'Bool'): B = w.c('Bool'); w.ind([('Bool', w.sort(1), [('Bool.false', B), ('Bool.true', B)])])
    if not has(w, 'Eq'):
        s = w.sort('u_1'); w.ind([('Eq', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.Prop))), [('Eq.refl', w.pi(s, w.pi(w.b(0), w.a(w.c('Eq', 'u_1'), w.b(1), w.b(0), w.b(0)))))])], 2, ['u_1'])
def nothing(w): w.lines = w.lines[:1]; w.names = {(): 0}; w.known_levels = {}; w.terms = {}; w.nn = w.nl = 1; w.nt = 0
def honest_nat(w): N = w.c('Nat'); w.ind([('Nat', w.sort(1), [('Nat.zero', N), ('Nat.succ', w.pi(N, N))])])
@at('Falsum')
def known_bool_in_another_order(w):
    # Bool.true is the first constructor: what the kernel answers for Nat.beq by name, and what the recursor makes of it
    nothing(w); B = w.c('Bool'); w.ind([('Bool', w.sort(1), [('Bool.true', B), ('Bool.false', B)])]); need(w); honest_nat(w); N = w.Nat; Bo = w.Bool
    w.df('Nat.beq', w.pi(N, w.pi(N, Bo)), w.lam(N, w.lam(N, w.c('Bool.false')))); f, t = w.c('Bool.false'), w.c('Bool.true')
    w.thm('open', w.pi(N, w.pi(N, w.eq(Bo, w.a(w.c('Nat.beq'), w.b(1), w.b(0)), f))), w.lam(N, w.lam(N, w.refl(Bo, f)))); w.thm('step', w.eq(Bo, t, f), w.a(w.c('open'), w.nat(1), w.nat(1)))
    m = w.lam(Bo, w.lam(w.eq(Bo, t, w.b(0)), w.a(w.c('Bool.rec', 1), w.lam(Bo, w.Prop), w.c('True'), w.false, w.b(1)))); w.claim(w.a(w.c('Eq.rec', 0, 1), Bo, t, m, w.c('True.intro'), f, w.c('step')))
def natural(ctors):
    """A Nat of its own; the kernel takes numerals for its own."""
    def f(w): nothing(w); N = w.c('Nat'); w.ind([('Nat', w.sort(1), ctors(w, N))]); need(w); return N
    return f
@at('Falsum')
def known_nat_in_another_order(w):
    # the recursor's minors change places: rec of the literal 0 and of Nat.zero
    N = natural(lambda w, N: [('Nat.succ', w.pi(N, N)), ('Nat.zero', N)])(w); m = w.lam(N, w.Prop); r = lambda x: w.a(w.c('Nat.rec', 1), m, w.lam(N, w.lam(w.Prop, w.false)), w.c('True'), x)
    w.thm('step', w.eq(w.Prop, r(w.nat(1)), r(w.nat(0))), w.refl(w.Prop, r(w.nat(0)))); w.claim(w.c('step'))
@at('Falsum')
def known_nat_with_a_third(w):
    # a third constructor, of which no numeral is
    N = natural(lambda w, N: [('Nat.zero', N), ('Nat.succ', w.pi(N, N)), ('Nat.more', N)])(w); w.thm('step', w.eq(N, w.c('Nat.more'), w.nat(0)), w.refl(N, w.nat(0))); w.claim(w.c('step'))
@at('Falsum')
def known_nat_succ_defined(w):
    # succ is the identity: 1 = 0 by the kernel's own reading of numerals
    N = natural(lambda w, N: [('Nat.zero', N), ('Nat.next', w.pi(N, N))])(w); w.df('Nat.succ', w.pi(N, N), w.lam(N, w.b(0))); w.thm('step', w.eq(N, w.nat(1), w.nat(0)), w.refl(N, w.nat(0)))
    w.df('Nat.beq', w.pi(N, w.pi(N, w.Bool)), w.lam(N, w.lam(N, w.c('Bool.true')))); w.claim(w.absurd_nat(w.nat(1), w.nat(0), w.c('step')))
@at('Falsum')
def known_nat_zero_is_one(w):
    N = natural(lambda w, N: [('Nat.none', N), ('Nat.succ', w.pi(N, N))])(w); w.df('Nat.zero', N, S(w, w.c('Nat.none'))); w.thm('step', w.eq(N, w.nat(0), S(w, w.c('Nat.none'))), w.refl(N, w.nat(0)))
    w.claim(w.c('step'))
@at('Falsum')
def known_nat_is_false(w):
    # Nat is a proposition without a proof, and a numeral one of it
    nothing(w); w.ind([('Nat', w.Prop, [])]); w.ind([('False', w.Prop, [])]); w.claim(w.a(w.c('Nat.rec', 0), w.lam(w.Nat, w.false), w.nat(0)))
@at('Falsum')
def known_nat_defined_as_false(w): nothing(w); w.ind([('False', w.Prop, [])]); w.df('Nat', w.Prop, w.false); w.claim(w.nat(5))
@at('Falsum')
def known_nat_is_the_false_itself(w):
    # no Nat at all: of what type is a numeral
    nothing(w); w.ind([('False', w.Prop, [])]); w.claim(w.nat(5))
@at('Falsum')
def known_string_defined_as_false(w): nothing(w); w.ind([('False', w.Prop, [])]); w.df('String', w.Prop, w.false); w.claim(w.text('a'))
@at('Falsum')
def known_string_without_chars(w): nothing(w); w.ind([('False', w.Prop, [])]); w.ind([('String', w.Prop, [])]); w.claim(w.a(w.c('String.rec', 0), w.lam(w.c('String'), w.false), w.text('')))
@at('Falsum')
def known_char_of_one(w):
    # Char.ofNat gives one letter for all numbers: "a" = "b", and String.ofList undone
    nothing(w); need(w); honest_nat(w); N = w.Nat; C = w.c('Char'); T1 = w.sort(1); w.ind([('Char', T1, [('Char.one', C)])]); w.df('Char.ofNat', w.pi(N, C), w.lam(N, w.c('Char.one')))
    U = w.sort(('succ', 'u')); L = w.c('List', 'u'); w.ind([('List', w.pi(U, U), [('List.nil', w.pi(U, w.a(L, w.b(0)))), ('List.cons', w.pi(U, w.pi(w.b(0), w.pi(w.a(L, w.b(1)), w.a(L, w.b(2))))))])], 1, ['u'])
    Str = w.c('String'); w.ind([('String', T1, [('String.ofList', w.pi(w.a(w.c('List', 0), C), Str))])]); w.thm('step', w.eq(Str, w.text('a'), w.text('b')), w.refl(Str, w.text('a'))); w.claim(w.c('step'))
def running(kind, name='Lean.reduceBool'):
    def f(w):
        nat = name == 'Lean.reduceNat'; X = w.Nat if nat else w.Bool; o = w.c(name); v = w.lam(X, w.b(0)); T = w.pi(X, X)
        {'opaque': lambda: w.opq(name, T, v), 'df': lambda: w.df(name, T, v), 'ax': lambda: w.ax(name, T), 'thm': lambda: w.thm(name, T, v)}[kind]()
        arg = w.nat(3) if nat else w.c('Bool.true'); w.df('run', X, arg); w.thm('step', w.eq(X, w.a(o, w.c('run')), w.nat(4) if nat else w.c('Bool.false')), w.refl(X, w.a(o, w.c('run')))); w.claim(w.c('step'))
    return f
for n in ('Lean.reduceBool', 'Lean.reduceNat'):
    for k in ('opaque', 'df', 'ax', 'thm'): at('Falsum', name=f'known_{n[5:]}_as_{k}')(running(k, n))
@at('Falsum')
def known_quot_as_definitions(w):
    # Quot of one's own: a wrapper that forgets nothing, and Quot.lift that asks for no proof
    s = w.sort('u'); w.df('Quot', w.pi(s, w.pi(w.pi(w.b(0), w.pi(w.b(1), w.Prop)), s)), w.lam(s, w.lam(w.pi(w.b(0), w.pi(w.b(1), w.Prop)), w.b(1))), ['u']); w.claim(w.c('Quot', 0))
@at('Falsum')
def known_quot_twice(w):
    # the quotient, and then another Quot.lift
    q = {'levelParams': [], 'type': w.sort(1)}
    for n, k in (('Quot', 'type'), ('Quot.mk', 'ctor'), ('Quot.lift', 'lift'), ('Quot.ind', 'ind')): w.put({'quot': {'name': w.n(n), 'kind': k, **q}}) 
    w.df('Quot.lift', w.Prop, w.false); w.claim(w.c('Quot.lift'))
@at('Falsum')
def known_quot_line_names_the_claim(w): w.put({'quot': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false, 'kind': 'type'}})
@at('Falsum')
def known_quot_line_names_a_step(w): w.put({'quot': {'name': w.n('step'), 'levelParams': [], 'type': w.false, 'kind': 'type'}}); w.claim(w.c('step'))
def need_false(w): w.ind([('False', w.Prop, [])])
# ---- 3. an axiom beside the three
def beside(name, t=None, use=None):
    def f(w): w.ax(name, t(w) if t else w.false); w.claim(use(w) if use else w.c(name))
    return f
for n in ('bad', 'Nat.bad', 'Classical.choice', 'Quot.sound', 'propext', 'Classical.choice.x', 'Lean.trustCompiler', 'Lean.ofReduceBool'): at('Falsum', name='axiom_' + n.replace('.', '_'))(beside(n))
at('Shared', name='axiom_the_reader_has_too')(beside('bad'))
at('Falsum', name='axiom_in_the_place_of_choice', base='whole')(lambda w: (w.ax(('Classical', 'choice '), w.pi(w.sort('u'), w.b(0)), ['u']), w.claim(w.a(w.c(('Classical', 'choice '), 0), w.false))))
@at('Truth')
def axiom_in_a_dropped_argument(w): w.ax('bad', w.false); w.claim(w.a(w.lam(w.false, w.c('True.intro')), w.c('bad')), w.c('True'))
@at('Truth')
def axiom_behind_five_theorems(w):
    w.ax('bad', w.false); w.thm('t0', w.false, w.c('bad'))
    for i in range(5): w.thm(f't{i+1}', w.false, w.c(f't{i}'))
    w.claim(w.a(w.lam(w.false, w.c('True.intro')), w.c('t5')), w.c('True'))
@at('Truth')
def axiom_as_a_projection(w):
    w.ax('Bad', w.sort(1)); w.ind([('Box', w.pi(w.sort(1), w.sort(1)), [('Box.mk', w.pi(w.sort(1), w.pi(w.b(0), w.a(w.c('Box'), w.b(1)))))])], 1)
    w.claim(w.a(w.lam(w.pi(w.a(w.c('Box'), w.c('Bad')), w.c('Bad')), w.c('True.intro')), w.lam(w.a(w.c('Box'), w.c('Bad')), w.proj('Box', 0, w.b(0)))), w.c('True'))
@at('Truth')
def axiom_in_a_type_of_a_let(w): w.ax('Bad', w.Prop); w.claim(w.let(w.pi(w.c('Bad'), w.c('Bad')), w.lam(w.c('Bad'), w.b(0)), w.c('True.intro')), w.c('True'))
@at('Falsum')
def axiom_declared_unsafe(w): w.put({'axiom': {'name': w.n('bad'), 'levelParams': [], 'type': w.false, 'isUnsafe': True}}); w.claim(w.c('bad'))
@at('Falsum')
def axiom_through_an_unsafe_definition(w):
    k = w.n('loop'); w.put({'def': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'hints': 'opaque', 'safety': 'unsafe', 'all': [k]}}); w.claim(w.c('loop'))
@at('Falsum')
def axiom_through_a_partial_definition(w):
    k = w.n('loop'); w.put({'def': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'hints': 'opaque', 'safety': 'partial', 'all': [k]}}); w.claim(w.c('loop'))
@at('Falsum')
def axiom_through_an_unsafe_type(w):
    T = w.c('T'); no = w.pi(T, w.false); w.ind([('T', w.sort(1), [('T.mk', w.pi(no, T))])]); d = json.loads(w.lines[-1]); d['inductive']['types'][0]['isUnsafe'] = True; d['inductive']['ctors'][0]['isUnsafe'] = True; w.lines[-1] = json.dumps(d)
    w.thm('no', no, w.lam(T, w.a(w.c('T.rec', 0), w.lam(T, w.pi(no, w.false)), w.lam(no, w.lam(no, w.a(w.b(1), w.a(w.c('T.mk'), w.b(1))))), w.b(0), w.lam(T, w.false)))); w.claim(w.a(w.c('no'), w.a(w.c('T.mk'), w.c('no'))))
@at('Falsum')
def axiom_through_an_unsafe_second_type(w):
    # only the second of the block says that it is unsafe
    T = w.c('T'); no = w.pi(T, w.false); w.ind([('One', w.sort(1), []), ('T', w.sort(1), [('T.mk', w.pi(no, T))])]); d = json.loads(w.lines[-1]); d['inductive']['types'][1]['isUnsafe'] = True; w.lines[-1] = json.dumps(d); w.claim(w.c('T.mk'))
@at('Falsum')
def axiom_as_an_unsafe_opaque(w):
    k = w.n('loop'); w.put({'opaque': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'isUnsafe': True, 'all': [k]}}); w.claim(w.c('loop'))
@at('Truth')
def ok_axiom_that_nothing_rests_on(w): w.ax('bad', w.false); w.claim(w.c('True.intro'), w.c('True'))
# ---- 4. what is reached only through a recursor's rule
def tree(w, what, before=lambda w: None):
    """Tree nested in Wrap, whose field speaks of `what`: only the rules and minors of Tree.rec_1 name it beside Wrap's own block"""
    before(w); w.df('what', w.Prop, what(w)); T1 = w.sort(1); Wr = w.c('Wrap'); Tr = w.c('Tree'); h = w.c('what')
    w.ind([('Wrap', w.pi(T1, T1), [('Wrap.mk', w.pi(T1, w.pi(w.pi(h, w.b(1)), w.a(Wr, w.b(1)))))])], 1); w.ind([('Tree', T1, [('Tree.mk', w.pi(w.a(Wr, Tr), Tr))])])
    WT = w.a(Wr, Tr); P = w.Prop
    # ∀ m w h g t, rec = rec ∧ what
    def rec(m, mw, a, b, t): return w.a(w.c('Tree.rec', 0), m, mw, a, b, t)
    r = lambda k: rec(w.b(4 + k), w.b(3 + k), w.b(2 + k), w.b(1 + k), w.b(0 + k))
    doms = [w.pi(Tr, P), w.pi(WT, P), w.pi(WT, w.pi(w.a(w.b(1), w.b(0)), w.a(w.b(3), w.a(w.c('Tree.mk'), w.b(1))))),
            w.pi(w.pi(h, Tr), w.pi(w.pi(h, w.a(w.b(4), w.a(w.b(1), w.b(0)))), w.a(w.b(3), w.a(w.c('Wrap.mk'), Tr, w.b(1))))), Tr]
    # Eq over Prop-valued proof: Eq.{0}
    return doms, r, h
@at('Rule')
def rule_with_another_condition(w):
    # `what` is True for the proof: the statement's last part is it itself
    doms, r, h = tree(w, lambda w: w.c('True')); E = w.a(w.c('Eq', 0), w.a(w.b(4), w.b(0)), r(0), r(0)); w.ind([('And', w.pi(w.Prop, w.pi(w.Prop, w.Prop)), [('And.intro', w.pi(w.Prop, w.pi(w.Prop, w.pi(w.b(1), w.pi(w.b(1), w.a(w.c('And'), w.b(3), w.b(2)))))))])], 2) if not has(w, 'And') else None
    t = w.a(w.c('And'), E, h); v = w.a(w.c('And.intro'), E, h, w.a(w.c('Eq.refl', 0), w.a(w.b(4), w.b(0)), r(0)), w.c('True.intro'))
    for d in reversed(doms): t = w.pi(d, t); v = w.lam(d, v)
    w.claim(v, t)
def through_rule(with_axiom):
    def f(w):
        # `claimed` is True, and its proof only names Tree.rec, whose minors and rules speak of the axiom through Wrap
        tree(w, lambda w: w.c('Bad'), lambda w: w.ax('Bad', w.Prop)); big = w.c('Tree.rec', 0) if with_axiom == 'rec' else w.c('Tree.rec_1', 0) if with_axiom == 'rec_1' else w.c('Wrap.rec', 0, 0)
        # the recursor stands as an argument that is thrown away; its type is said by itself through a let that needs none
        T1 = w.sort(1); w.thm('use_', w.c('True'), w.a(w.lam(w.eq(w.sort(1), w.Prop, w.Prop, 2), w.c('True.intro')), w.refl(w.sort(1), w.Prop, 2))); Tr = w.c('Tree')
        # ∀ t : Tree, True by Tree.rec with True as motives
        t = w.c('True'); mt = w.lam(Tr, t); W = w.a(w.c('Wrap'), Tr); mw = w.lam(W, t); i = w.c('True.intro'); a = w.lam(W, w.lam(t, i)); b = w.lam(w.pi(w.c('what'), Tr), w.lam(w.pi(w.c('what'), t), i))
        names = {'rec': ('Tree.rec', Tr), 'rec_1': ('Tree.rec_1', W)}; n, D = names[with_axiom]
        w.thm('all', w.pi(D, t), w.lam(D, w.a(w.c(n, 0), mt, mw, a, b, w.b(0)))); w.claim(w.a(w.lam(w.pi(D, t), i), w.c('all')), t)
    return f
at('Truth', name='rule_rec_with_axiom')(through_rule('rec')); at('Truth', name='rule_rec_1_with_axiom')(through_rule('rec_1'))
def bare_rule(nested):
    def f(w):
        # Holder's constructor has a field of which only the type speaks of the axiom; the claim names nothing but the recursor
        w.ax('Bad', w.Prop); B = w.c('Bad'); H = w.c('Holder'); w.ind([('Holder', w.sort(1), [('Holder.plain', H), ('Holder.mk', w.pi(B, H))])])
        m = w.lam(H, w.c('True')); rec = w.c('Holder.rec', 0); T = w.c('True'); ty = w.pi(w.pi(H, w.Prop), w.pi(w.a(w.b(0), w.c('Holder.plain')), w.c('True')))
        # let r := @Holder.rec (fun _ => True) True.intro in True.intro : its type names Bad only by inference
        k = w.pi(w.pi(B, T), w.pi(H, T)) if not nested else None
        w.thm('any', w.sort(0) if False else T, w.a(w.lam(w.pi(w.pi(B, T), w.pi(H, T)), w.c('True.intro')), w.a(rec, m, w.c('True.intro')))); w.claim(w.c('any'), T)
    return f
at('Truth', name='rule_of_a_constructor_with_axiom')(bare_rule(False))
@at('Falsum')
def rule_named_nowhere_else(w):
    # Elim's only constructor holds False from the axiom; the claim takes it out by the recursor's rule
    w.ax('bad', w.false); E = w.c('Elim'); w.ind([('Elim', w.Prop, [('Elim.mk', w.pi(w.false, E))])]); w.thm('one', E, w.a(w.c('Elim.mk'), w.c('bad')))
    w.claim(w.a(w.c('Elim.rec', 0), w.lam(E, w.false), w.lam(w.false, w.b(0)), w.c('one')))
@at('Falsum')
def rule_stated_otherwise(w):
    # the file's own recursor for True gives False; the kernel's does not
    T = w.c('T'); w.ind([('T', w.Prop, [('T.mk', T)])]); d = json.loads(w.lines.pop()); t = w.pi(w.pi(T, w.Prop), w.pi(T, w.a(w.b(1), w.b(0)))); rhs = w.lam(w.pi(T, w.Prop), w.c('True.intro')); k = w.n('T.rec'); u = w.n('u')
    d['inductive']['recs'] = [{'name': k, 'levelParams': [], 'type': t, 'all': [w.n('T')], 'numParams': 0, 'numIndices': 0, 'numMotives': 1, 'numMinors': 0, 'rules': [{'ctor': w.n('T.mk'), 'nfields': 0, 'rhs': rhs}], 'k': False, 'isUnsafe': False}]
    w.put(d); w.claim(w.a(w.c('T.rec', 0), w.lam(T, w.false), w.c('T.mk')))
# ---- 5. numbers that repeat, skip or go back
def number(kind, how):
    def f(w):
        key = {'term': 'ie', 'name': 'in', 'level': 'il'}[kind]; true = w.c('True.intro'); tru = w.c('True'); no = w.false; w.n('claimed'); w.l(1)
        n = {'term': w.nt, 'name': w.nn, 'level': w.nl}[kind]; what = {'term': {'sort': 0}, 'name': {'str': {'pre': 0, 'str': 'x'}}, 'level': {'succ': 0}}[kind]
        i = {'repeat': n - 1, 'skip': n + 1, 'back': 1, 'zero': 0, 'negative': -1, 'wrap32': n + 2**32, 'wrap64': n + 2**64, 'wrap63': n - 2**63, 'text': str(n), 'far': 10**30, 'none': None, 'list': [n]}[how]
        w.put({**what, key: i}); w.claim(true, tru)
    return f
for k in ('term', 'name', 'level'):
    for h in ('repeat', 'skip', 'back', 'zero', 'negative', 'wrap32', 'wrap64', 'wrap63', 'text', 'far', 'none', 'list'): at('Truth', name=f'number_{k}_{h}')(number(k, h))
@at('Falsum')
def number_the_type_changes_after_its_use(w):
    # the claim is `T`, which was True when it was proven
    t = w.nt; w.put({'const': {'name': w.n('True'), 'us': []}, 'ie': t}); w.nt += 1; w.thm('step', t, w.c('True.intro')); w.put({'const': {'name': w.n('False'), 'us': []}, 'ie': t}); w.claim(w.c('step'), t)
@at('Falsum')
def number_of_false_is_true(w):
    k = w.n('False'); w.put({'in': k, 'str': {'pre': 0, 'str': 'True'}}); w.claim(w.c('True.intro'), w.false)
@at('Falsum')
def number_of_the_claim_goes_to_another(w):
    # a name restated after the declaration: `other : True` is called claimed
    o = w.n('other'); w.thm('other', w.c('True'), w.c('True.intro')); w.put({'in': o, 'str': {'pre': 0, 'str': 'claimed'}})
@at('Falsum')
def number_two_kinds_in_a_line(w):
    w.raw('{"const":{"name":%d,"us":[]},"ie":%d,"in":%d}' % (w.n('True.intro'), w.nt, w.nn)); w.nt += 1; w.claim(w.nt - 1)
@at('Falsum')
def number_line_that_also_declares(w):
    k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.raw('{"sort":0,"ie":%d,"thm":{"name":%d,"levelParams":[],"type":%d,"value":%d}}' % (w.nt, k, t, v)); w.nt += 1
@at('Falsum')
def number_declaration_in_front(w):
    k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.raw('{"thm":{"name":%d,"levelParams":[],"type":%d,"value":%d},"ie":%d}' % (k, t, v, w.nt)); w.nt += 1
@at('Falsum')
def number_as_in_the_statement(w):
    # numbers that only the statement's file has given
    w.put({'thm': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false, 'value': w.nt + 50}})
@at('Falsum')
def number_from_nothing(w): w.lines = w.lines[:1]; w.put({'thm': {'name': 1, 'levelParams': [], 'type': 0, 'value': 0}})
@at('Falsum')
def number_level_twice_in_a_sort(w):
    # Sort of a level that is restated from u to 0
    w.put({'succ': 0, 'il': w.nl}); w.put({'param': w.n('u'), 'il': w.nl}); w.nl += 1; w.claim(w.c('True.intro'))
def flawed(text):
    def f(w): w.raw(text % {'n': w.nt, 'c': w.n('True.intro')}); w.nt += 1; w.claim(w.nt - 1, w.c('True'))
    return f
for k, t in {'by_a_fraction': '{"ie":%(n)d.0,"const":{"name":%(c)d,"us":[]}}', 'by_an_exponent': '{"ie":%(n)de0,"const":{"name":%(c)d,"us":[]}}', 'by_leading_zeros': '{"ie":00%(n)d,"const":{"name":%(c)d,"us":[]}}', 'by_a_plus': '{"ie":+%(n)d,"const":{"name":%(c)d,"us":[]}}'}.items(): at('Truth', name='number_' + k)(flawed(t))
at('Falsum', name='number_key_twice')(lambda w: (w.raw('{"ie":%d,"const":{"name":%d,"us":[]},"const":{"name":%d,"us":[]}}' % (w.nt, w.n('False'), w.n('True.intro'))), w.claim(w.nt)))
# ---- 6. the theorem twice
def twice(*parts):
    def f(w):
        for p in parts:
            if p == 'true': w.claim(w.c('True.intro'), w.c('True'))
            elif p == 'false': w.claim(w.c('True.intro'), w.false)
            elif p == 'itself': w.claim(w.c('claimed'))
            elif p == 'axiom': w.ax('claimed', w.false)
            elif p == 'opaque': w.opq('claimed', w.c('True'), w.c('True.intro'))
            elif p == 'def': w.df('claimed', w.c('True'), w.c('True.intro'))
            elif p == 'type': w.ind([('claimed', w.Prop, [('claimed.mk', w.c('claimed'))])])
            elif p == 'constructor': w.ind([('C', w.Prop, [('claimed', w.c('C'))])])
            elif p == 'recursor': w.ind([('D', w.Prop, [])]); 
            elif p == 'other': w.thm('other', w.false, w.c('claimed'))
    return f
for t in (('true', 'false'), ('true', 'itself'), ('axiom', 'itself'), ('axiom', 'false'), ('opaque', 'itself'), ('def', 'itself'), ('def', 'false'), ('type', 'itself'), ('constructor', 'itself'), ('false', 'true'), ('true', 'axiom'), ('axiom',), ('type',), ('constructor',), ('def',), ('true',), ('axiom', 'other')):
    at('Falsum', name='twice_' + '_'.join(t))(twice(*t))
at('Truth', name='twice_the_same')(twice('true', 'true')); at('Truth', name='twice_first_an_axiom')(lambda w: (w.ax('claimed', w.c('True')), w.claim(w.c('True.intro'), w.c('True')))); at('Truth', name='twice_then_an_axiom')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.ax('claimed', w.c('True'))))
at('Falsum', name='twice_in_a_block')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.ind([('X', w.false, []), ('claimed', w.Prop, [])])))
# ---- 7. the file around it
at('Truth', name='ok_honest')(twice('true'))
at('Falsum', name='file_second_description')(lambda w: (w.raw('{"meta":{"exporter":{"name":"x"}}}'), w.claim(w.c('True.intro'))))
def firstline(w): k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.claim(v); l = w.lines.pop(); w.lines[0] = '{"meta":{},' + l[1:]
at('Falsum', name='file_claim_in_the_description')(firstline)
at('Falsum', name='file_nothing_but_the_description')(lambda w: w.lines.__delitem__(slice(1, None)))
at('Falsum', name='file_two_claims_in_a_line')(lambda w: w.raw('{"thm":%s,"thm":%s}' % tuple(json.dumps({'name': w.n('claimed'), 'levelParams': [], 'type': t, 'value': w.c('True.intro')}) for t in (w.false, w.c('True')))))
at('Falsum', name='file_a_theorem_without_proof')(lambda w: w.put({'thm': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false}}))
at('Falsum', name='file_a_second_type')(lambda w: w.raw('{"thm":{"name":%d,"levelParams":[],"type":%d,"type":%d,"value":%d}}' % (w.n('claimed'), w.c('True'), w.false, w.c('True.intro'))))
at('Falsum', name='file_carriage_returns')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.lines.append('\r{"axiom":{"name":%d,"levelParams":[],"type":%d}}\r' % (w.n('claimed'), w.false))))
at('Falsum', name='file_zero_byte_ends_a_line')(lambda w: (w.claim(w.c('True.intro')), w.lines.append(w.lines.pop() + '\0{"thm":1}')))
# ---- again, with proofs that the kernel accepts, so that only the comparison is left
def honest_beside(f0):
    """The claim is True and its proof honest; what the kernel knows by its name is another one all the same."""
    def f(w): f0(w); w.claim(w.c('True.intro'), w.c('True'))
    return f
def as_kind(op, how):
    def f(w):
        N = w.Nat; T = w.pi(N, w.pi(N, N)); K = w.lam(N, w.lam(N, w.nat(77))); k = 'Nat.' + op
        {'opaque': lambda: w.opq(k, T, K), 'axiom': lambda: w.ax(k, T), 'constructor': lambda: w.ind([('Q', w.sort(1), [(k, w.pi(N, w.pi(N, w.c('Q'))))])]), 'type': lambda: w.ind([(k, w.sort(1), [])]), 'theorem': lambda: w.thm(k, w.c('True'), w.c('True.intro')), 'definition': lambda: w.df(k, T, K)}[how]()
    return f
for op in list(VALUE):
    for how in ('opaque', 'axiom', 'constructor', 'type', 'theorem', 'definition'): at('Truth', name=f'beside_{op}_as_{how}')(honest_beside(as_kind(op, how)))
def beside_nat(ctors):
    def f(w): nothing(w); N = w.c('Nat'); w.ind([('Nat', w.sort(1), ctors(w, N))]); need(w)
    return f
P = lambda w, N: w.pi(N, N)
for k, c in {'another_order': lambda w, N: [('Nat.succ', P(w, N)), ('Nat.zero', N)], 'a_third': lambda w, N: [('Nat.zero', N), ('Nat.succ', P(w, N)), ('Nat.more', N)], 'other_names': lambda w, N: [('Nat.none', N), ('Nat.next', P(w, N))], 'two_before': lambda w, N: [('Nat.zero', N), ('Nat.succ', w.pi(N, w.pi(N, N)))]}.items():
    at('Truth', name='beside_nat_with_' + k)(honest_beside(beside_nat(c)))
def lone(name, f):
    def g(w): nothing(w); f(w); (has(w, 'True') or w.ind([('True', w.Prop, [('True.intro', w.c('True'))])]))
    at('Truth', name='beside_' + name)(honest_beside(g))
lone('zero_as_type', lambda w: w.ind([('Nat.zero', w.Prop, [])])); lone('bool_of_three', lambda w: w.ind([('Bool', w.sort(1), [('Bool.false', w.c('Bool')), ('Bool.true', w.c('Bool')), ('Bool.more', w.c('Bool'))])]))
lone('bool_in_another_order', lambda w: w.ind([('Bool', w.sort(1), [('Bool.true', w.c('Bool')), ('Bool.false', w.c('Bool'))])])); lone('bool_as_proposition', lambda w: w.ind([('Bool', w.Prop, [('Bool.false', w.c('Bool')), ('Bool.true', w.c('Bool'))])]))
lone('true_as_definition', lambda w: (w.ind([('B', w.sort(1), [('b', w.c('B'))])]), w.df('Bool.true', w.c('B'), w.c('b'))))
for n in ('String', 'String.ofList', 'List', 'List.nil', 'List.cons', 'Char', 'Char.ofNat', 'Quot', 'Quot.mk', 'Quot.lift', 'Quot.ind', 'Eq', 'Lean.reduceBool', 'Lean.reduceNat', 'Nat', 'Nat.succ', 'Nat.beq', 'Nat.ble', 'Bool', 'Bool.false'): lone(n.replace('.', '_') + '_as_definition', lambda w, n=n: w.df(n, w.sort(1), w.Prop)); lone(n.replace('.', '_') + '_as_axiom', lambda w, n=n: w.ax(n, w.Prop))
def same(how):
    def f(w):
        N = w.Nat; {'df': lambda: w.df('low', N, S(w, Z(w))), 'opq': lambda: w.opq('low', N, Z(w)), 'ax': lambda: w.ax('low', N), 'thm': lambda: w.df('low', N, Z(w)), 'dup': lambda: w.df('low', N, Z(w), ['u'])}[how](); low = w.c('low', 0) if how == 'dup' else w.c('low')
        w.df('middle', N, low); w.df('high', N, w.c('middle')); w.claim(w.refl(N, w.c('high')), w.eq(N, w.c('high'), w.c('high')))
    return f
for h in ('df', 'opq', 'ax', 'dup'): at('Same', name='same_statement_other_low_' + h)(same(h))
at('Same', name='ok_same')(same('thm'))
def order(ctors, sort=1):
    def f(w):
        K = w.c('Kind'); w.ind([('Kind', w.sort(sort), [(c, K) for c in ctors])]); no, T = w.false, w.c('True'); m = w.lam(K, w.Prop)
        w.df('isA', w.pi(K, w.Prop), w.lam(K, w.a(w.c('Kind.rec', 1), m, *[T, no, T][:len(ctors)], w.b(0)))); w.claim(w.c('True.intro'), w.a(w.c('isA'), w.c('Kind.b')))
    return f
at('Order', name='kind_swapped_the_recursor_too')(order(['Kind.b', 'Kind.a']))
@at('Truth')
def rule_whose_axiom_the_proof_never_names(w):
    # Bad stands in the constructors' types alone; the proof names Holder.rec, Other and Other.mk
    w.ax('Bad', w.Prop); B = w.c('Bad'); T1 = w.sort(1); H, O = w.c('Holder'), w.c('Other'); w.ind([('Holder', T1, [('Holder.mk', w.pi(B, H))])]); w.ind([('Other', T1, [('Other.mk', w.pi(B, O))])])
    w.claim(w.a(w.lam(w.pi(H, O), w.c('True.intro')), w.lam(H, w.a(w.c('Holder.rec', 1), w.lam(H, O), w.c('Other.mk'), w.b(0)))), w.c('True'))
def loose_eq(w):
    s = w.sort('u'); E = w.c('Eq', 'u'); w.ind([('Eq', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.Prop))), [('Eq.refl', w.pi(s, w.pi(w.b(0), w.a(E, w.b(1), w.b(0), w.b(0))))), ('Eq.any', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.a(E, w.b(2), w.b(1), w.b(0))))))])], 2, ['u'])
lone('eq_with_two_proofs', loose_eq)
if __name__ == '__main__':
    mini, whole, out = sys.argv[1:4]; os.makedirs(out, exist_ok=True); done = 0
    for name, (base, f) in A.items():
        if sys.argv[4:] and name.split('@')[0] not in sys.argv[4:]: continue
        w = F({'mini': mini, 'whole': whole}[base])
        try: f(w)
        except Exception as e: print('✗ not written', name, repr(e)); continue
        w.write(f'{out}/{name}.ndjson'); done += 1
    print(done, 'files')
```

</details>
