import Runtime.Terms.Shared
import Runtime.Note
import Runtime.Foreign
import Lean.Compiler.InitAttr

/-!
Libraries that a program loads while it runs (`lean/src/Lean/LoadDynlib.lean`): lists of modules (Note.lean), whose code
is interpreted from their files as that of any other module that is imported. To load one says where its modules are; its
initializer runs those of the module and of all it imports, each once. A library of C has functions for interpreted code.
-/

namespace Runtime.Library
open Lean
open Runtime.Terms (lent)

@[extern "lean_set_initializing"] opaque setInitializing (initializing : Bool) : BaseIO Unit
@[extern "lean_run_mod_init_core"] opaque isStarted (symbol : @& String) : IO Bool

/-- The library of a module that came with Lean, whose files are where Lean's modules are, by the name of the file:
`libLake_shared` for `Lake`. -/
def ofLean? (path : System.FilePath) : IO (Option Note.Module) := do
  let path ← IO.FS.realPath path
  let own ← getLibDir (← getBuildDir)
  let (some folder, some stem) := (path.parent, path.fileStem) | return none
  if !(← own.pathExists) || folder != (← IO.FS.realPath own) then return none
  let name := ((stem.dropPrefix "lib").dropSuffix "_shared").toString.toName
  return some { name, initializer := mkModuleInitializationFunctionName name, folder := own, content := "" }

/-- The path is lent. -/
@[export lean_dynlib_load]
def load (path : Address) : IO (List Note.Module) := do
  let path : System.FilePath ← lent path
  let { modules, foreign } ← match ← ofLean? path with
    | some module => pure { modules := [module] }
    | none => Note.read path
  for library in foreign do Foreign.load library.toString
  let known ← searchPathRef.get
  let folders := (modules.map (·.folder)).eraseDups.filter (!known.contains ·)
  searchPathRef.set (known ++ folders)
  return modules

/-- Both are lent. -/
@[export lean_dynlib_get]
def module? (library symbol : Address) : BaseIO (Option Note.Module) := do
  let modules : List Note.Module ← lent library
  let symbol : String ← lent symbol
  return modules.find? (·.initializer == symbol)

/-- The modules whose built-in initializers ran: only libraries run these, so an import may have run the others before. -/
initialize startedBuiltins : IO.Ref NameSet ← IO.mkRef {}

/-- Runs what a module has to do before it is used, if the program has not compiled it and it is not done yet. -/
unsafe def initializeModule (env : Environment) (name : Name) (index : Nat) : IO Unit := do
  if ← isStarted (mkModuleInitializationFunctionName name (env.getModulePackageByIdx? index)) then return
  for (marked, done) in [(builtinInitAttr, startedBuiltins), (regularInitAttr, interpretedModInits)] do
    if (← done.get).contains name then continue
    done.modify (·.insert name)
    for (constant, action) in marked.ext.getModuleEntries env index do
      if action.isAnonymous then
        (← IO.ofExcept (env.evalConst (checkMeta := false) (IO Unit) {} constant))
      else
        runInit env {} constant action

/-- To import ends the state in which initializers may run, so it is brought back for them. -/
@[export lean_dynlib_symbol_run_as_init]
unsafe def initialize_ (_library symbol : Address) : IO Unit := do
  let module : Note.Module ← lent symbol
  let (wasInitializing, runsInitializers) := (← initializing, ← isInitializerExecutionEnabled)
  let env ← Runtime.markPersistent (← importModules #[{ module := module.name }] {})
  setInitializing wasInitializing
  if runsInitializers then enableInitializersExecution
  for name in env.header.moduleNames, index in [0:env.header.moduleNames.size] do
    initializeModule env name index

end Runtime.Library
