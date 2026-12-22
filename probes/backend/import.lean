import Lean
/-! Modules imported without running their extensions' code: `import <module>…` prints what the environment holds. -/
open Lean

unsafe def main (names : List String) : IO Unit := do
  initSearchPath (← findSysroot)
  let env ← importModules (names.toArray.map fun name => { module := name.toName }) {} (loadExts := false)
  IO.println s!"{env.header.moduleNames.size} modules, {env.constants.map₁.size} constants"
  for name in [``Nat.add_comm, ``List.map, ``Array.foldl, ``Classical.em] do
    IO.println s!"{name} : {(env.find? name).map (·.type)}"
