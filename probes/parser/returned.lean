syntax:(10) "foo " term : term
#check foo x
syntax (priority := (5+1)) "bar " term:(10+1) : term
#check bar x
infix:(60+5) " +++ " => Nat.add
#check 1 +++ 2
