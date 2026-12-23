import Lean
open Lean Elab Command
initialize mineExt : SimplePersistentEnvExtension Name (Array Name) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun a => a.flatten }
initialize registerBuiltinAttribute {
  name := `mine, descr := "mine", add := fun n _ _ => modifyEnv (mineExt.addEntry · n) }
register_option mine.size : Nat := { defValue := 3 }
@[noinline] def Extending.count (n : Nat) : Nat := Id.run do
  let mut s := 0
  for i in 0...n do s := (s * 31 + i) % 1000003
  return s
syntax "#mine" ident : command
elab_rules : command | `(#mine $x) => do logInfo m!"{x.getId} {mine.size.get (← getOptions)} {mineExt.getState (← getEnv)} {Extending.count 1000}"
