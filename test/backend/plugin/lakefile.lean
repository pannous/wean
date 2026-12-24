import Lake
open Lake DSL

package plugins

/-- Modules that say when they are initialized. -/
@[default_target]
lean_lib Registry where
  precompileModules := true

/-- Made on the plugins of `Registry`. -/
@[default_target]
lean_lib Classic where
  precompileModules := true

/-- One initializer of it fails. -/
@[default_target]
lean_lib Failing where
  precompileModules := true

/-- Made on Lake, whose library is loaded when this one is. -/
@[default_target]
lean_lib OnLake where
  precompileModules := true

require beside from "beside"

/-- Modules named as wean's own. -/
@[default_target]
lean_lib Runtime where
  precompileModules := true

lean_lib Kernel where
  globs := #[.submodules `Kernel]

lean_lib Certificates where
  globs := #[.submodules `Certificates]

lean_lib Shared where
  roots := #[`Shared.Here]

lean_lib Same

@[default_target]
lean_exe small where
  root := `Small

@[default_target]
lean_exe onLean where
  root := `OnLean
  supportInterpreter := true

/-- Programs that are a `module`, on all of Lean and without it. -/
@[default_target]
lean_exe phases where
  root := `Phases
  supportInterpreter := true

@[default_target]
lean_exe phasesAlone where
  root := `PhasesAlone

lean_lib wean

lean_exe taken where
  root := `Taken
