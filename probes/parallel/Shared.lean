import Std.Sync
/-! What several stacks do with the same objects. Each line says what comes out for any order, so the output is always the same. -/
def rounds := 20000
def workers := 8

def each (act : Nat → IO Unit) : IO Unit := do
  let tasks ← (List.range workers).mapM fun i => IO.asTask (act i)
  for task in tasks do IO.ofExcept task.get

def constant : Array Nat := (Array.range 100000).map (· * 3)
@[noinline] def slow (n : Nat) : Nat := (List.range n).foldl (· + ·) 0

def main : IO Unit := do
  let count ← IO.mkRef 0
  each fun _ => do for _ in [0:rounds] do count.modify (· + 1)
  IO.println s!"count: {← count.get}"

  -- a reference of Lean's own, which lasts
  IO.setRandSeed 1
  each fun _ => do for _ in [0:rounds] do IO.stdGenRef.modify fun state => (stdNext state).2
  IO.println s!"numbers: {repr (← IO.stdGenRef.get)}"

  let atStart ← IO.mkRef #[]
  each fun i => do for j in [0:rounds / 10] do atStart.modify (·.push (i * rounds + j))
  let all := (← atStart.get).qsort (· < ·)
  IO.println s!"array: {all.size} {all.foldl (· + ·) 0}"

  let list ← IO.mkRef (List.range 100)
  each fun i => do
    for j in [0:rounds] do
      if j % 3 == 0 then list.set (List.range (100 + (i + j) % 7)) else
      let seen ← list.get
      if seen.length < 100 || seen.head? != some 0 then throw (IO.userError "a list that nobody made")
  IO.println s!"list: {(← list.get).head?}"

  let mutex ← Std.Mutex.new (0, 0)
  each fun _ => do
    for _ in [0:rounds / 10] do
      mutex.atomically (modify fun (a, b) => (a + 1, b + 2))
  IO.println s!"mutex: {← mutex.atomically get}"

  let thunks := (Array.range 1000).map fun i => Thunk.mk fun _ => slow i
  let sums ← IO.mkRef 0
  each fun _ => do
    let sum := thunks.foldl (fun sum thunk => sum + thunk.get) 0
    sums.modify (· + sum)
  IO.println s!"thunks: {← sums.get}"

  each fun i => do
    unless constant[i]! == 3 * i do throw (IO.userError "another constant")
  IO.println s!"constant: {constant.size}"

  let promises ← (List.range 200).mapM fun _ => IO.Promise.new (α := Nat)
  let ends := promises.map fun promise => promise.result!.map (· + 1)
  let tasks ← promises.zipIdx.mapM fun (promise, i) => IO.asTask (promise.resolve i)
  for task in tasks do IO.ofExcept task.get
  IO.println s!"promises: {(ends.map Task.get).foldl (· + ·) 0}"

  let rec deep : Nat → Task Nat
    | 0 => .pure 1
    | n + 1 => (deep n).bind fun a => (Task.spawn fun _ => a).map (· + 1)
  IO.println s!"chain: {(deep 2000).get}"

  let shared := (List.range 1000).map toString
  let lengths := (List.range 200).map fun i => Task.spawn fun _ => (shared.map fun s => (s ++ toString i).length).foldl (· + ·) 0
  IO.println s!"shared: {(lengths.map Task.get).foldl (· + ·) 0}"

  let sleepers ← (List.range 20).mapM fun i => IO.asTask do IO.sleep (UInt32.ofNat (20 - i)); return i
  IO.println s!"sleepers: {← sleepers.mapM fun task => IO.ofExcept task.get}"

  let endless ← IO.asTask do
    while !(← IO.checkCanceled) do IO.sleep 1
    return "canceled"
  IO.cancel endless
  IO.println s!"{← IO.ofExcept endless.get}"
