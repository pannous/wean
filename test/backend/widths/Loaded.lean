/-- The first word of the target: `wasm64` or `wasm32` in a program of wean's. -/
def addresses : String := (System.Platform.target.splitOn "-").headD ""

/-- What is small with one width is an object with the other. -/
def powers : List Nat := [29, 30, 31, 32, 62, 63, 64].map (2 ^ ·)

/-- What each program here says: how wide it is if it gets a word, else what it computes. -/
def answer (computed : String) (words : List String) : IO Unit := IO.println (if words.isEmpty then computed else addresses)
