module
import Lean.Attributes
meta import Unstarted
open Lean

/-- All that Lean's modules register is there, though the program names few of them. -/
public def main : IO Unit := do
  for (name, declaration) in ← getOptionDeclsArray do IO.println s!"option {name} {declaration.defValue}"
  for extension in ← persistentEnvExtensionsRef.get do IO.println s!"extension {extension.name}"
  for name in (← getBuiltinAttributeNames).toArray.qsort Name.lt do IO.println s!"attribute {name}"
