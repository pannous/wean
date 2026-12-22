# Why wap's exact reals are right  

lib/exact.wap, lib/polynomials.wap and lib/reals.wap compute in a field closed under + − × ÷, roots of any degree of  
any element, and ℯ to any real power. A Real is a fraction of two sums of terms c·√r·π^a·ℯ^x·α₁^k₁⋯. Here c is  
rational, r is a squarefree whole number, a is rational, and x is any Real. Each αᵢ is a root: a real root of a monic  
polynomial whose coefficients are Reals built before it, picked out as the one root between two rational bounds where  
the polynomial changes sign.  

`==` is exact. The one external theorem is Schanuel (proof cited below), plus Besicovitch. `<` and `digits` use  
rigorous rational bounds that are refined until they decide. The Lean twin lives in ~/dev/script/lean4/hyper:  
- Hyper/ExactFraction.lean, PiEFieldDomain.lean: the fraction field, no axioms.  
- Hyper/PiERadicalField.lean: the independence of terms.  
- Hyper/Schanuel.lean: the theorem.  
- Hyper/RealClosure.lean: the zero test of roots, proven, no axioms.  

`lean(x)` writes a Real without roots as that project's `Fraction` source, so Lean can check wap's results.  

## The chain  

1. **Fractions of whole numbers** (lib/exact.wap). An Exact is n/d in lowest terms with d > 0. This normal form is  
   unique, so structural equality is equality in ℚ.  

2. **Sums of terms** (`summed`). A sum is a finite map from keys (r, a, x, roots with powers) to nonzero rationals.  
   `summed` merges alike terms and drops zeros. `times` multiplies keys:  
   - the π and ℯ exponents add;  
   - √a·√b = g·√(ab/g²) with g = gcd(a, b), so radicands stay squarefree;  
   - root powers add, and `reduced` replaces αᵈ by the lower powers its monic polynomial gives.  

   Lean: PiEFieldDomain.lean (`toAlg_simplify`, a ring hom into ℚ[ℚ×ℚ], no axioms).  

3. **The field of fractions** (`fraction`, `==`). a/b = c/d is decided as a·d − c·b = 0 on sums: the fraction field of  
   an integral domain. Lean: ExactFraction.lean, `Rep.Equivalent` and `Field (Frac P)`, no axioms.  

4. **Sums without roots are zero exactly when every coefficient is.** Collect all exponents x that occur, together with  
   the exponents inside them, down the tower. Pick a ℚ-basis c₁…cₘ of them. The tower is well-founded: an exponent is  
   a strictly smaller expression than the term it sits in, so this collection, and `==` recursing into exponents,  
   ends.  
   - **Schanuel's theorem** (Hyper/Schanuel.lean, the axiom `schanuel`). It was proven December 2026 in OpenAI's  
     release "Arithmetic tensor geometry, periods and transcendence"  
     (https://github.com/openai/math/blob/0a7d702ba75db81ba09de7600adeefcd637588c1/lean/docs/382.md) and checked by  
     Andrew Sutherland (https://math.mit.edu/~drew/schanuel/). It stays an axiom in Lean only because Mathlib does not  
     have it formalized yet. Apply it to c₁…cₘ, iπ, which are ℚ-linearly independent:  
     trdeg ℚ(c, iπ, ℯ^c, −1) ≥ m + 1. Inductively down the tower, the cᵢ are algebraic over ℚ(π, ℯ^c of lower  
     exponents). So π, ℯ^c₁…ℯ^cₘ are algebraically independent, also over ℚ̄. Hence the monomials π^a·ℯ^x for distinct  
     (a, x) are linearly independent over ℚ̄. Lindemann–Weierstrass is the special case of algebraic exponents.  
   - **Besicovitch (1940).** The √r of distinct squarefree r are linearly independent over ℚ.  

   Given Σ c·√r·π^a·ℯ^x = 0, group by (a, x). Each group's coefficient Σ c·√r is in ℚ̄, so it is 0 by Schanuel, and  
   then each c is 0 by Besicovitch. Lean states this as `radical_monomials_linearIndependent` (PiERadicalField.lean),  
   derived from π and ℯ's independence (`pi_e_algebraically_independent`, PiEFieldIndependence.lean, a case of  
   `schanuel`) and Besicovitch.  

5. **Sums with roots** (`vanishes`). Take the deepest root α of the sum, with polynomial P over the field K of the  
   Reals below it. Read the sum as a polynomial Z in α over K, with degree below deg P after `reduced`.  
   - α is a root of Z exactly when it is one of g = gcd(P, Z). Lean: `RealClosure.aeval_eq_zero_iff_gcd`, from Bezout.  
     The gcd runs in lib/polynomials.wap over K, whose `==` is decided by induction on depth.  
   - g divides P, and P = Yᵏ − s is squarefree (`RealClosure.squarefree_X_pow_sub_C`), so g is squarefree too.  
     α is the only root of P in its bounds [l, h], and l < α < h. So g(α) = 0 exactly when g(l)·g(h) < 0.  
     Lean: `RealClosure.sign_change_iff`, from the intermediate value theorem. Both signs are signs of Reals in K: the  
     bounds are narrowed until neither g(l) nor g(h) is zero, and those signs are decided in the next step.  

   A constant gcd decides at once that the sum is not zero.  

6. **Order and digits** (`sign`, `bounds`, `digits`). A nonzero Real has a sign. The rational bounds of every part  
   are rigorous:  
   - π by Machin's series with its error bound;  
   - ℯ^r by a scaled series rounded outward;  
   - roots by bisection, or by Newton steps kept only when both sign checks still bracket the root.  

   The bounds close in as precision doubles, so once `==` has said nonzero, a precision exists where they exclude 0.  
   `<` and `digits` refine until then. No float decides anything.  

## Function values: pragmatic, not proven  

lib/exact_reals.wap stops at the steps above: every `==` there is decided. lib/reals.wap adds the function values  
sin(x), cos(x) and log(x) of any real x, and any positive real to any power, x^y = ℯ^(y·log(x)). A function value is  
a generator without a polynomial, kept once per text (so log(2) − log(2) is formally 0). Its bounds come from its  
argument's bounds:  
- sin: from the middle, reduced by whole turns of 2π, plus half the argument's width, because sin changes no faster  
  than its argument;  
- cos: as sin(x + π/2);  
- log: monotone, from 2·atanh((r − 1)/(r + 1)) after halving or doubling r into [1, 2), plus k·log 2.  

Function values satisfy equations their terms do not show: sin(1)² + cos(1)² = 1, ℯ^log(2) = 2 (`exp` folds  
ℯ^(q·log b) back into b^q). So a sum holding one is zero where it is formally zero (sound), or else where its bounds  
hold 0 to `MOST_DIGITS` digits. That last case is not proven: it is the pragmatic reading. Proving is optional in wap,  
and Richardson's theorem says no general decision exists. Order and digits stay rigorous: their bounds are proven  
bounds.  

## What stays outside  

- In lib/exact_reals.wap: logarithms, bases other than ℯ to irrational powers, sin and cos off whole multiples of π/2  
  (lib/reals.wap takes them as function values).  
- `∈ ℚ` for a Real with roots: it would take norms down the tower. `rational(x)` refuses.  
- The polynomial of a root is Yᵏ − s as built, not the minimal one. `==` does not need it minimal, but `text` shows  
  √(3 + 2√2) as written, not as 1 + √2.  
- ℝ itself: `x ∈ ℝ` is yes for every Real. ℝ is the theory's name for the reals, never computed.  
