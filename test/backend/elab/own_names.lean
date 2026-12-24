/-! Names that wean's own program has too are the file's own. -/
def Note.write (n : Nat) : Nat := n + 41
def Certificates.withOne (n : Nat) : Nat := n + 41
def Command.unknown (n : Nat) : Nat := n + 41
#eval Note.write 1
#eval Certificates.withOne 1
#eval Command.unknown 1
