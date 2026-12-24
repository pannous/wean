module

import Registry.Basic

initialize IO.println "PhasesAlone"
meta initialize IO.println "PhasesAlone, for the compiler"

public def main : IO Unit := do
  IO.println s!"started with {(← Registry.entries.get).size} entries"
