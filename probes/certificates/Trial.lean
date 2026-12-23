import Bridge
open Wap
theorem a : type_of% @«ordered» := by prove_export
theorem b : type_of% @«doubles» := by prove_export
theorem c : ∀ x y : «int», «166#78 <= (int, int) -> bool» («166#40 * (int, int) -> int» x y) («166#38 + (int, int) -> int» («166#40 * (int, int) -> int» x x) («166#40 * (int, int) -> int» y y)) = .«yes» := by prove_export
theorem d : ∀ x y : «nat: int where it >= 0», «166#75 != (int, int) -> bool» x.1 y.1 = .«yes» → «166#76 < (int, int) -> bool» x.1 y.1 = .«no» → «166#77 > (int, int) -> bool» x.1 y.1 = .«yes» := by prove_export
theorem false_one : ∀ x y : «int», «166#78 <= (int, int) -> bool» x («166#38 + (int, int) -> int» x y) = .«yes» := by prove_export
#print axioms c
