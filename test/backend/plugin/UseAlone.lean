import Runtime.Memory
#eval (Runtime.word 3, Runtime.isSmall 3)
#eval show IO Unit from do IO.println (← Runtime.seen.get)
