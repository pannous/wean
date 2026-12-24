import Lean
/-! Options that Lean's C registers belong to no declaration. -/
open Lean

run_meta
  let anonymous := (← getOptionDecls).toList.filter (·.2.declName.isAnonymous)
  IO.println s!"{anonymous.map (·.1)}"
