import Init.Notation
namespace Lean.Parser.Tactic
syntax configItem := "+" ident
syntax optConfig := (colGt configItem)*
syntax (name := r) "rewrite" optConfig : tactic
macro "rw " c:optConfig : tactic => `(tactic| rewrite $c)
macro "rw " c:optConfig : tactic => `(tactic| rewrite $c:optConfig)
