/-! More memory than an address of 32 bits can name: arrays of 6 GB, whose pages nobody touches but the first (test/backend/width.sh). -/

def main : IO Unit := do
  let mut kept := #[]
  for i in [0:6] do
    let marks ← IO.mkRef i.toUInt8
    kept := kept.push ((ByteArray.emptyWithCapacity (1000000000 + i)).push (← marks.get))
  IO.println s!"{kept.map (·.toList)}"
