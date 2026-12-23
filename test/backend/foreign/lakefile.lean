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
