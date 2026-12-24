import Lean
import Same

/-- On all of Lean, whose functions are not in the program. -/
def main : IO Unit := do
  sameNames
  IO.println s!"{Lean.versionString} {(Lean.Json.parse "[1]").toOption.map (·.compress)}"
