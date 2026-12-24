/-! What one stack pays: nanoseconds for one step of each kind, the least of five rounds. -/
def steps := 20000000

@[noinline] def makes (n : Nat) (seed : Nat) : Nat := Id.run do
  let mut pair := (seed, seed)
  for i in [0:n] do pair := (pair.2, i)
  return pair.1

/-- Takes an owner of an element and gives it back, each step. -/
@[noinline] def last (a b : String) : String := if a.utf8ByteSize < b.utf8ByteSize then b else a
@[noinline] def counts (n : Nat) (texts : Array String) : Nat := Id.run do
  let mut text := ""
  for i in [0:n] do text := last texts[i % 8]! text
  return text.length

@[noinline] def reads (n : Nat) (ref : IO.Ref (List Nat)) : IO Nat := do
  let mut sum := 0
  for _ in [0:n] do sum := sum + (← ref.get).length
  return sum
@[noinline] def changes (n : Nat) (ref : IO.Ref (Array Nat)) : IO Unit := do
  for i in [0:n] do ref.modify (·.set! 0 i)

def measured (name : String) (act : Nat → IO Nat) : IO Unit := do
  let mut least := 0
  for round in [0:5] do
    let start ← IO.monoNanosNow
    let result ← act round
    let time := (← IO.monoNanosNow) - start
    if result == 12345 then IO.println ""
    if round == 0 || time < least then least := time
  let tenths := least * 10 / steps
  IO.println s!"{name}: {tenths / 10}.{tenths % 10} ns"

def main (words : List String) : IO Unit := do
  let texts := (Array.range 8).map fun i => s!"text {i + words.length}"
  let lastingTexts := #["a", "b", "c", "d", "e", "f", "g", "h"]
  let list ← IO.mkRef [words.length]
  let array ← IO.mkRef (Array.replicate 8 words.length)
  measured "an object made and freed" (fun round => return makes (steps + round) words.length)
  measured "an owner more and less, of one stack" (fun round => return counts (steps + round) texts)
  measured "an owner more and less, of what lasts" (fun round => return counts (steps + round) lastingTexts)
  measured "a reference read, of one stack" (fun _ => reads steps list)
  measured "a reference changed, of one stack" (fun _ => do changes steps array; return 0)
  -- what a task has seen is of several stacks from then on
  let texts ← IO.ofExcept (← IO.asTask (do return texts.push (← IO.monoMsNow).repr)).get
  let action ← IO.asTask (do return (← list.get).length + (← array.get).size)
  if (← IO.ofExcept action.get) == 0 then IO.println ""
  measured "an owner more and less, of several" (fun round => return counts (steps + round) texts)
  measured "a reference read, of several" (fun _ => reads steps list)
  measured "a reference changed, of several" (fun _ => do changes steps array; return 0)
