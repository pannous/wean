/-! Counts that a machine of 64 bits holds, asked of an empty file. -/
#eval do
  let (handle, path) ← IO.FS.createTempFile
  for count in [1000000000, 3000000000, 4294967295, 4294967296] do
    try IO.println s!"{count}: {(← handle.read count).size}" catch error => IO.println s!"{count}: {error}"
  IO.FS.removeFile path
