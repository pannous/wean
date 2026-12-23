/-! Tasks that wait for something outside are at work at once as many as there are threads, and no more; those that have a thread
of their own are not counted, nor is one that waits for another task. -/

def many : Nat := 200

/-- The most tasks that were in the middle of `act` together. -/
def mostAtOnce (priority : Task.Priority) (act : IO Unit) : IO Nat := do
  let counts ← IO.mkRef (0, 0)
  let tasks ← (List.range many).mapM fun _ => IO.asTask (prio := priority) do
    counts.modify fun (now, most) => (now + 1, max most (now + 1))
    act
    counts.modify fun (now, most) => (now - 1, most)
  for task in tasks do IO.ofExcept (← IO.wait task)
  return (← counts.get).2

#eval return decide ((← mostAtOnce .default (IO.sleep 20)) < many)
#eval return decide ((← mostAtOnce .default (IO.sleep 20)) > 1)
#eval return (← mostAtOnce .dedicated (IO.sleep 500)) == many

/-- Each waits for the next one: none could end if those that wait took the place of the others. -/
def chain : Nat → IO Nat
  | 0 => do IO.sleep 1; return 0
  | n + 1 => do return (← IO.ofExcept (← IO.wait (← IO.asTask (chain n)))) + 1

#eval chain many
