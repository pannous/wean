import Lean.Parser.Term
namespace One
def p := leading_parser "one"
namespace Inner
scoped notation "inner" => 1
end Inner
end One
namespace Two
def p := leading_parser "two"
end Two
namespace Out.One
def p := leading_parser "out"
end Out.One
section
open Two
open One hiding p
#check `(p| two)
end
section
open Out
#check `(One.p| one)
end
section
open One hiding Inner
open Inner
def inner := 1
end
section
open One
open Inner
def inner := 1
