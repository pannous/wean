import Lean
import Runtime
open Lean
/-! What the runtime still lacks of the functions Init and Std name, with their compiled signatures. -/
run_meta do
  let env ← getEnv
  let provided := (List.range env.header.modules.size).foldl (init := ({} : Std.HashSet Name)) fun set i =>
    (exportAttr.ext.getModuleEntries env i).foldl (fun set (_, s) => set.insert s) set
  let mut lines := #[]
  for i in [0:env.header.modules.size] do
    let m := env.header.moduleNames[i]!
    if m.getRoot == `Lean || m.getRoot == `Runtime then continue
    for (n, d) in externAttr.ext.getModuleEntries env i do
      match d.entries with
      | [.standard _ s] =>
        if provided.contains (.mkSimple s) then continue
        let sig := match IR.findEnvDecl env n with
          | some d => " ".intercalate (d.params.toList.map fun (p : IR.Param) => (if p.borrow then "@" else "") ++ toString (format p.ty)) ++ " → " ++ toString (format d.resultType)
          | none => "?"
        lines := lines.push s!"{m}: {s} : {sig}"
      | [] => pure ()
      | l => lines := lines.push s!"{m}: {n} other form {l.length}"
  IO.println ("\n".intercalate lines.toList)
