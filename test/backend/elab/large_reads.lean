/-! A read may ask for far more than the file has, more even than 32 bits can count. -/

def readings : IO Unit := do
  let (file, path) ← IO.FS.createTempFile
  file.putStr "hello"
  file.flush
  for count in [3, 0, 0xffffffff, 0x100000000] do
    IO.println s!"{count}: {(← (← IO.FS.Handle.mk path .read).read count).size}"
  IO.FS.removeFile path

#eval readings
