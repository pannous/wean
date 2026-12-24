import Lake
open Lean Elab Command
/-- Asks a function of Lake. -/
elab "asks" : command => do
  logInfo m!"{Lake.defaultLakeDir} {repr (Lake.StdVer.parse "1.2.3" |>.toOption.map toString)}"
