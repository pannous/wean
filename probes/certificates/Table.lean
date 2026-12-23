import Certificates.Fingerprint
open Lean Certificates
/-! Prints the tables of Fingerprint.lean, made from Lean's own library. -/
def known : List Name := [``Nat, ``Nat.zero, ``Nat.succ, ``Bool, ``Bool.false, ``Bool.true, ``String, ``String.ofList, ``List, ``List.nil, ``List.cons, ``Char, ``Char.ofNat, ``Eq, ``Eq.refl,
  ``Quot, ``Quot.mk, ``Quot.lift, ``Quot.ind] ++ KERNEL_OPERATIONS
#eval show CoreM Unit from do
  let view := viewOf (← getEnv)
  let line (c : Name) : IO Unit := match (((constantFingerprint c).run.run view).run' {}).run with
    | .ok d => IO.println s!"  (``{c}, \"{d}\"),"
    | .error e => throw (.userError e)
  known.forM (line ·); IO.println ""
  [``propext, ``Quot.sound, ``Classical.choice].forM (line ·)
