import Lean.Parser.Term
namespace Own
def imports := leading_parser Lean.Parser.sepBy1 Lean.Parser.ident ", "
private def hidden := leading_parser Lean.Parser.sepBy1 Lean.Parser.ident ", "
def again := imports
def alternative := Lean.Parser.Term.matchAlt (rhsParser := Lean.Parser.termParser)
#check `(again| a, b)
#check `(hidden| a, b)
#check `(alternative| | x => x)
def grouped := Lean.Parser.ppGroup <| imports
def either := imports <|> Lean.Parser.Term.matchAlt
#check `(grouped| a)
#check `(either| a, b)
