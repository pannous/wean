import Lean
import Runtime
open Lean
run_meta do
  for name in [``Runtime.load, ``Runtime.lean_usize_land, ``USize.land, ``Runtime.keep] do
    match getExternAttrData? (← getEnv) name with
    | some data => logInfo m!"{name}: {data.entries.map fun | .adhoc b => s!"adhoc {b}" | .inline b t => s!"inline {b} {t}" | .standard b t => s!"standard {b} {t}" | .opaque => "opaque"}"
    | none => logInfo m!"{name}: none"
