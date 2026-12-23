"""questions.py <export.lean> <out.lean>: the export with four open questions behind it, as wap will write them"""
import hashlib, sys
statements = ["type_of% @«ordered»", "type_of% @«doubles»",
 "∀ x y : «nat: int where it >= 0», «166#75 != (int, int) -> bool» x.1 y.1 = .«yes» → «166#76 < (int, int) -> bool» x.1 y.1 = .«no» → «166#77 > (int, int) -> bool» x.1 y.1 = .«yes»",
 "∀ x y : «int», «166#78 <= (int, int) -> bool» x («166#38 + (int, int) -> int» x y) = .«yes»"]
text = open(sys.argv[1]).read()
questions = "".join(f"theorem «question {hashlib.sha256(s.encode()).hexdigest()}» : {s} := sorry\n" for s in statements)
at = text.rindex("end Wap")
open(sys.argv[2], "w").write(text[:at] + questions + text[at:])
