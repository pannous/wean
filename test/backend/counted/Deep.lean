/-! How deep calls go, by three ways: `calls` needs a place on the stack for each, `turns` and `passes` none, however many. -/
partial def calls (n : Nat) : Nat := if n == 0 then 0 else calls (n - 1) + 1
partial def turns (n sum : Nat) : Nat := if n == 0 then sum else turns (n - 1) (sum + 1)
mutual
partial def passes (n : Nat) (say : Nat → IO Unit) : IO Unit := if n == 0 then say n else passesOn (n - 1) say
partial def passesOn (n : Nat) (say : Nat → IO Unit) : IO Unit := if n == 0 then say n else passes (n - 1) say
end
/-- Deep, back, and deep again: what was given back is there anew. -/
def often (n times : Nat) : Nat := times.fold (init := 0) fun _ _ sum => sum + calls n

def main (arguments : List String) : IO Unit := do
  let [way, count] := arguments | throw <| .userError "Deep <way> <count>"
  let some n := count.toNat? | throw <| .userError "no number"
  match way with
  | "calls" => IO.println (calls n)
  | "turns" => IO.println (turns n 0)
  | "passes" => passes n fun left => IO.println s!"{left} left"
  | "often" => IO.println (often n 100)
  | _ => throw <| .userError "no such way"
