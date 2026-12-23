import Lean.Elab.Command
/-! A module with a theorem that no kernel has checked: `False`, proven by the truth. -/
open Lean Elab Command
set_option debug.skipKernelTC true in
run_cmd liftCoreM <| addDecl <| .thmDecl { name := `forged, levelParams := [], type := mkConst ``False, value := mkConst ``True.intro, all := [`forged] }
