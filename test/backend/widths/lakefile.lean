import Lake
open Lake DSL

package widths

/-- What lake itself is. -/
script addresses do
  IO.println System.Platform.target
  return 0

/-- What a running `lean` loads. -/
@[default_target]
lean_lib Loaded where
  precompileModules := true

lean_lib OnLean

/-! Programs that do not import Lean, and some that do. Lean's own lake gives `-m64` to C's compiler, for which it changes nothing. -/

@[default_target]
lean_exe plain where
  root := `Programs.Plain

@[default_target]
lean_exe plainAsks where
  root := `Programs.PlainAsks
  moreLinkArgs := #["-m64"]

@[default_target]
lean_exe onLean where
  root := `Programs.OnLean
  supportInterpreter := true

@[default_target]
lean_exe onLeanAsks where
  root := `Programs.OnLeanAsks
  supportInterpreter := true
  moreLinkArgs := #["-m64"]

/-! C's linker has no 32 bits here, so these are only for wean. -/

lean_exe plainAsksNarrow where
  root := `Programs.PlainAsksNarrow
  moreLinkArgs := #["-m32"]

lean_exe onLeanAsksNarrow where
  root := `Programs.OnLeanAsksNarrow
  supportInterpreter := true
  moreLinkArgs := #["-m32"]

lean_lib Asking where
  moreLinkArgs := #["-m32"]
