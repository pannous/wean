section
namespace A.B
end A.B
end
section foo
end foo
open A B
open scoped A
open A hiding b
open A (b)
open A renaming b -> c
open A in
section
declare_syntax_cat q (behavior := both)
syntax u := "a"
notation:5 (name := z) "a" x:5 y => f
elab "a" x:term : term => f
binder_predicate x "a" y:term => f
def p (a : Parser) (b : Nat := 5) : Parser := a
@[term_parser 5] def p : Parser := a
attribute [term_parser] x
export A (b)
@[a] public meta section
mutual
def x := 1
end
