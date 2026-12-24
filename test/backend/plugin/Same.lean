import Runtime
import Kernel.Main
import Certificates.Library

/-- What the package's modules answer that are named as wean's own. -/
def sameNames : IO Unit := do
  IO.println s!"{Runtime.word 2} {Runtime.isSmall 9} {← Runtime.extend "seen"} {Note.read Note.firstLine}"
  IO.println s!"{Kernel.judgeLines 1} {Certificates.taken 1} {← Certificates.found.get} {← Registry.entries.get}"
