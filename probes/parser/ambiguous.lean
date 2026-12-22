import Lean.Parser.Term
namespace One
def p := leading_parser "one"
def q := leading_parser "one"
end One
namespace Two
def p := leading_parser "two"
end Two
open One Two
#check `(q| one)
namespace Two
#check `(p| two)
end Two
#check `(p| two)
