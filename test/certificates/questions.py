"""questions.py <export.lean> <out.lean>: a program's export with open questions behind it, as wap and Wax write them.
Prints a line for each: its digest, and whether it is true."""
import hashlib
import sys

QUESTIONS = {
    "type_of% @«ordered»": True,
    "type_of% @«doubles»": True,
    "(type_of% @«ordered») ∧ type_of% @«doubles»": True,
    "∀ n m : Nat, n * n = 2 * (m * m) → n = 0": True,
    "(type_of% @«ordered») → False": False,
}
END = "\nend W"

exported, asked = sys.argv[1:]
text = open(exported).read()
theorems = ""
for statement, true in QUESTIONS.items():
    digest = hashlib.sha256(statement.encode()).hexdigest()
    theorems += f"theorem «question {digest}» : {statement} := sorry\n"
    print(digest, "proved" if true else "open")
at = text.rindex(END)
open(asked, "w").write(text[:at] + "\n" + theorems + text[at:])
