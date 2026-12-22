prelude
syntax:1023 stx:1024 "+" : stx
macro_rules
  | `(stx| $p + ) => `(stx| many1($p))
macro:1023 "!" x:stx:1024 : stx => `(stx| notFollowedBy($x))
macro "(" p:prec ")" : prec => return p
@[inherit_doc] scoped infixr:90 " o "  => Function.comp
syntax (name := foo) (priority := 5) "a" sepBy(term, ",", ", ", allowTrailingSep) unicode("a", "b") &"q" ident : term
def x : Parser := leading_parser "a" >> b
open A B in
notation "a" x:5 y => f x y
