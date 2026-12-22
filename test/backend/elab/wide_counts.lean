/-! A count of bytes that no memory holds is an error that a program can catch, wherever bytes are asked for. -/
def said (act : IO ByteArray) : IO Unit := do
  try IO.println s!"{(← act).size} bytes" catch error => IO.println error

def most : USize := 0 - 1

#eval do
  let (handle, path) ← IO.FS.createTempFile
  said (handle.read most)
  said (IO.getRandomBytes most)
  said (handle.read 16)
  said (IO.getRandomBytes 16)
  IO.FS.removeFile path
