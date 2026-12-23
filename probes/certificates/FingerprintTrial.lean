import Fingerprint
open Lean Certificates
#eval show CoreM Unit from do
  let env ← getEnv
  let (r, t) := (kernelFingerprint.run env.find?).run {}
  logInfo m!"{(match r with | .ok d => toString d | .error e => e : String)} {t.size}"
  let start ← IO.monoMsNow
  let some i := env.find? ``Nat.sub_add_cancel | return
  let (r, t) := ((statementFingerprint i.levelParams i.type).run env.find?).run t
  logInfo m!"{(match r with | .ok d => toString d | .error e => e : String)} {t.size} {(← IO.monoMsNow) - start} ms"
