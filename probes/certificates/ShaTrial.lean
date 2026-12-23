import Sha256
open Certificates
def main (files : List String) : IO Unit := do
  for file in files do
    let d := sha256 (← IO.FS.readBinFile file)
    unless Digest.ofString? (toString d) == some d do throw <| .userError "not read back"
    IO.println s!"{d}  {file}"
