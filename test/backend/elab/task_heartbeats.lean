/-! A task's heartbeats begin anew, also where its waiter runs it; what runs at once goes on with those of who calls it. -/
def millions : BaseIO Nat := return (← IO.getNumHeartbeats) / 1000000

def main : IO Unit := do
  IO.setNumHeartbeats 5000000
  let ofPool ← BaseIO.asTask millions
  let ofItsOwn ← BaseIO.asTask millions .dedicated
  let atOnce ← BaseIO.mapTask (fun (_ : Nat) => millions) (.pure 0) (sync := true)
  IO.println s!"{ofPool.get} {ofItsOwn.get} {atOnce.get} {← millions}"

#eval main
