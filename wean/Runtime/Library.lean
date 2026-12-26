import wean.Runtime.Terms.Shared
import wean.Runtime.Note
import wean.Runtime.Foreign
import Lean.Compiler.InitAttr

/-!
Libraries that a program loads while it runs (`lean/src/Lean/LoadDynlib.lean`): lists of modules (Note.lean) with their code. To
load one brings the code into the program, for good, and says where its modules are; the initializer of a module runs those of
all it imports and its own, each once. A list without code has its modules interpreted from their files as any other that is
imported. A library of C has functions for compiled and interpreted code. Of the libraries that come with Lean one that a library
was made with, as Lake's, is loaded when it is needed; the system does that for those of C.
-/

namespace Runtime.Library
open Lean
open Runtime.Terms (lent)

@[extern "lean_set_initializing"] opaque setInitializing (initializing : Bool) : BaseIO Unit
@[extern "lean_run_mod_init_core"] opaque runInitializer (symbol : @& String) : IO Bool
@[extern "wean_has_module"] opaque hasModule (initializer : @& String) : BaseIO Bool

/-- Where Lean's modules are. -/
def ownFolder : IO System.FilePath := do getLibDir (← getBuildDir)
/-- The file of the library that came with Lean for a module: `libLake_shared` for `Lake`. -/
def fileOfLean (module : Name) : IO System.FilePath :=
  return (← ownFolder) / s!"lib{module}_shared" |>.addExtension (if System.Platform.isOSX then "dylib" else "so")
def initializerOf (module : Name) : String := mkModuleInitializationFunctionName module

/-- The module that such a library is of. -/
def ofLean? (path : System.FilePath) : IO (Option Note.Module) := do
  let path ← IO.FS.realPath path
  let own ← ownFolder
  let (some folder, some stem) := (path.parent, path.fileStem) | return none
  if !(← own.pathExists) || folder != (← IO.FS.realPath own) then return none
  let name := ((stem.dropPrefix "lib").dropSuffix "_shared").toString.toName
  return some { name, initializer := initializerOf name, folder := own, content := "" }

/-- That of a library that came with Lean are the modules below the one that it is named for. -/
def read (path : System.FilePath) : IO Note.Library := do
  let library ← Note.read path
  return (← ofLean? path).elim library fun module => { library with modules := [module] }

/-- The libraries whose code is in the program, by their files. -/
initialize loaded : IO.Ref (List (System.FilePath × List Note.Module)) ← IO.mkRef []

/-- Has a library linked anew for this wean, in its own place; whether that was done. -/
def relinked (path : System.FilePath) : IO Bool :=
  return (← placed path.toString fun path => hostRelink (textBytes path)) != 0

mutual

/-- Brings the code of a library into the program. Code for another wean is made anew, once. -/
partial def takeCode (path : System.FilePath) (code : Note.Code) (mayLink : Bool := true) : IO Unit := do
  let data ← extend code.dataBytes.toAddress
  let outcome ← placed path.toString fun path => hostLoad (textBytes path) code.begins.toUInt64 data.toUInt64
  if outcome == Loading.done.ctorIdx.toUInt64 then return
  giveBack data (← extend 0)
  if outcome == Loading.lacking.ctorIdx.toUInt64 then
    let mark := valueAt (← textOfC (← hostLacking))
    if ← bringsOfLean (Note.moduleOfMark mark) then return ← takeCode path code mayLink
    refuse s!"it was made with {mark}, which no library loaded before it has"
  if mayLink && (← relinked path) then
    if let some code := (← Note.read path).code then return ← takeCode path code (mayLink := false)
  if outcome == Loading.unreadable.ctorIdx.toUInt64 then
    let why : String := valueAt (← textOfC (← hostLacking))
    refuse s!"this host cannot run it: {why}"
  refuse "it was made on another wean than this one, remove it and make it again"
where
  refuse {α : Type} (reason : String) : IO α := throw (.userError s!"error loading library, {path}: {reason}")

/-- Loads the library that came with Lean for a module, unless it is there already; whether there is more now than before. -/
partial def bringsOfLean (module : Name) : IO Bool := do
  let root := module.getRoot
  let path ← fileOfLean root
  if (← hasModule (initializerOf root)) || !(← path.pathExists) then return false
  takeLibrary path (← read path)
  hasModule (initializerOf root)

/-- A module is there once: a library of modules that are all there brings nothing, and one with some of them does not fit. One that a wean
of the other width made is made anew, as any of another wean. -/
partial def takeLibrary (path : System.FilePath) (library : Note.Library) (mayLink : Bool := true) : IO Unit := do
  let some code := library.code | return
  let path ← IO.FS.realPath path
  unless library.width == toString width do
    if mayLink && (← relinked path) then return ← takeLibrary path (← read path) (mayLink := false)
    throw (.userError s!"error loading library, {path}: its code has {library.width} addresses, and this program {width} ones")
  let (there, new) ← library.modules.partitionM (hasModule ·.initializer)
  if new.isEmpty then return
  if let module :: _ := there then
    let owner := (← loaded.get).find? (·.2.any (·.name == module.name))
    throw (.userError s!"error loading library, {path}: its module {module.name} is in {owner.elim "the program" (toString ·.1)} already")
  takeCode path code
  loaded.modify ((path, library.modules) :: ·)

end

/-- The path is lent. -/
@[export lean_dynlib_load]
def load (path : Address) : IO (List Note.Module) := do
  let path : System.FilePath ← lent path
  let library@{ modules, foreign, .. } ← read path
  for library in foreign do Foreign.load library.toString
  takeLibrary path library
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
  if ← runInitializer (mkModuleInitializationFunctionName name (env.getModulePackageByIdx? index)) then return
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
  if ← runInitializer module.initializer then return
  let (wasInitializing, runsInitializers) := (← initializing, ← isInitializerExecutionEnabled)
  let env ← Runtime.markPersistent (← importModules #[{ module := module.name }] {})
  setInitializing wasInitializing
  if runsInitializers then enableInitializersExecution
  for name in env.header.moduleNames, index in [0:env.header.moduleNames.size] do
    initializeModule env name index

end Runtime.Library
