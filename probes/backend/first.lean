prelude
set_option autoImplicit false
universe u
inductive N : Type where
  | zero : N
  | succ (n : N) : N
#check N.rec
#check fun (n : N) => N.succ n
def one : N := N.succ N.zero
#print one
#check nothing
