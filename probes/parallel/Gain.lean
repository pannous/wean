/-! What several cores bring to tasks that make many objects of their own: the same work in 1, 2, 4 and 8 tasks. -/
def objects (seed count : Nat) : Nat := Id.run do
  let mut list := []
  let mut sum := 0
  for i in [0:count] do
    list := (i * seed, toString i) :: list
    if i % 1000 == 999 then
      sum := sum + list.foldl (fun sum (n, text) => sum + n % 7 + text.length) 0
      list := []
  return sum

def main (words : List String) : IO Unit := do
  let count := (words.head?.bind String.toNat?).getD 4000000
  for tasks in [1, 2, 4, 8] do
    let start ← IO.monoMsNow
    let parts := (List.range tasks).map fun i => Task.spawn fun _ => objects (i + 1) (count / tasks)
    let sum := parts.foldl (fun sum part => sum + part.get) 0
    IO.println s!"{tasks} tasks: {sum}"
    IO.eprintln s!"{tasks} tasks: {(← IO.monoMsNow) - start} ms"
