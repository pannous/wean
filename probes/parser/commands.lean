prelude
import Init.Meta
import Init.Tactics
import Init.Data.ToString
open Lean
macro "make" doc?:(docComment)? opt:("of")? n:ident s:str : command => do
  let str := n.getId.toString ++ "!"
  let (kind, p) ← if opt.isNone then pure (mkIdentFrom n (`Made ++ n.getId), ← `(stx| "none"))
    else pure (mkIdentFrom n (n.getId.appendAfter "?"), ← `(stx| ident))
  let descr := quote ((doc?.map (·.getDocString)).getD "none")
  `($[$doc?:docComment]? syntax (name := $kind:ident) $(quote str):str $p $s:str (num)? : tactic
    example := $descr)
make foo "bar"
make of foo "baz"
syntax "spaces" ident,+ : command
macro_rules
  | `(spaces $a:ident) => `(namespace $a)
  | `(spaces $a, $b,*) => `(namespace $a spaces $b,*)
spaces A, B, C
syntax "in_space" : tactic
theorem x : True := by
  in_space
  foo! none bar 2
  foo! y baz
