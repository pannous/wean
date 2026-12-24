import Lake
open System Lake DSL

package numbers

input_file numbers.c where
  path := "numbers.c"
  text := true

target numbers.o pkg : FilePath := do
  buildO (pkg.buildDir / "c" / "numbers.o") (← numbers.c.fetch) #["-fPIC"]

@[default_target]
lean_lib Numbers where
  precompileModules := true
  moreLinkObjs := #[numbers.o]

@[default_target]
lean_exe run where
  root := `Main

lean_lib Extending

/-- It imports Lean, whose compiled code is not in it. -/
@[default_target]
lean_exe importing where
  root := `Importing
  supportInterpreter := true

/-- Its interpreter finds the program's own functions. -/
@[default_target]
lean_exe interpreting where
  root := `Interpreting
  supportInterpreter := true

lean_lib Unstarted

@[default_target]
lean_exe listing where
  root := `Listing

@[default_target]
lean_exe compiling where
  root := `Compiling
  supportInterpreter := true

@[default_target]
lean_exe addressing where
  root := `Addressing
