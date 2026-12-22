import Lean.Parser.Term
@[term_parser] def tst := leading_parser "foo " >> Lean.Parser.termParser
#check foo 1
@[term_parser] def after := trailing_parser " behind"
#check 1 behind
section
@[local command_parser] def called := leading_parser "called"
called
end
called
