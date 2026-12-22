import Lean.Parser.Term
open Lean Parser
def body : Parser := { fn := fun _ s => s }
@[term_parser] def programmed := leading_parser "foo " >> body
#check foo
