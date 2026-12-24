import Lean
import Registry

open Lean Elab Command

initialize marks : SimplePersistentEnvExtension Name (Array Name) ← registerSimplePersistentEnvExtension {
  addEntryFn := Array.push
  addImportedFn := fun entries => entries.flatten
}

initialize Registry.add "Classic"

syntax (name := markSyntax) "mark " ident : command

@[command_elab markSyntax] def elabMark : CommandElab
  | `(mark $name) => do
    modifyEnv (marks.addEntry · name.getId)
    logInfo m!"{marks.getState (← getEnv)}, {Registry.sum}, {Registry.twice (Registry.adder 1) 2}"
  | _ => throwUnsupportedSyntax

syntax "primes" : term
macro_rules
  | `(primes) => `($(quote Registry.primes.size))
