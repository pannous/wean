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
