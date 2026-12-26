import Lean

/-!
The functions of a program by their names. Two packages may name a function alike, as long as no module sees both. Lean's
own programs tell them apart by the package in the symbol (`getSymbolStem`), but its `importModules` refuses them. Here
such modules are imported without the constants that another one holds too, and each module means by a name the function
that it sees.
-/

open Lean Lean.IR

namespace Backend

/-! ## Where modules are -/

/-- The first part of the names of wean's own modules, which no other module may have. -/
def ownRoot : Name := `wean

/-- The folders of the modules that are known apart from the search path. -/
structure Folders where
  /-- Of the modules that the program is made of. -/
  noted : NameMap System.FilePath := {}
  /-- Of the runtime. -/
  runtime : Option System.FilePath := none

/-- wean's own modules are in its folder, those of the program where they were made, and the others in the first folder of the
search path that has the file: many may have modules whose names begin alike. -/
def Folders.fileOf (folders : Folders) (module : Name) : IO System.FilePath := do
  let fileIn (folder : System.FilePath) := modToFilePath folder module "olean"
  if ownRoot.isPrefixOf module then if let some folder := folders.runtime then return fileIn folder
  if let some folder := folders.noted.find? module then return fileIn folder
  let some folder ← (← searchPathRef.get).findM? fun folder => (fileIn folder).pathExists | findOLean module
  return fileIn folder

/-! ## Import -/

/-- The files of a module's data, each a continuation of the one before. -/
def dataFiles (file : System.FilePath) : IO (Array System.FilePath) := do
  let files := #[file, OLeanLevel.server.adjustFileName file, OLeanLevel.private.adjustFileName file]
  let (first, _) ← readModuleData file
  return if first.isModule then files else #[file]

/-- The files of a module's compiled code, if it has some apart from its data. -/
def codeFiles (file : System.FilePath) : IO (Array System.FilePath) :=
  #["ir.sig", "ir"].map file.withExtension |>.filterM (·.pathExists)

/-- The files of the modules that Lean's search would not find. -/
def filesApart (folders : Folders) (modules : Array Name) : IO (NameMap ImportArtifacts) :=
  modules.foldlM (init := {}) fun apart module => do
    let file ← folders.fileOf module
    let found ← try some <$> findOLean module catch _ => pure none
    if found == some file then return apart
    return apart.insert module (.ofArrays #[← dataFiles file, ← codeFiles file])

def without (held : NameSet) (data : ModuleData) : ModuleData :=
  let kept := (data.constNames.zip data.constants).filter (!held.contains ·.1)
  { data with constNames := kept.map (·.1), constants := kept.map (·.2) }

/-- Copies in the folder of the modules that define what one before them defines too, without that. -/
def copiesApart (folders : Folders) (folder : System.FilePath) (modules : Array Name) : IO (NameMap ImportArtifacts) := do
  let mut held : NameSet := {}
  let mut copies := {}
  for module in modules, place in 0...modules.size do
    let file ← folders.fileOf module
    let files ← dataFiles file
    let parts := (← readModuleDataParts files).map (·.1)
    let some whole := parts.back? | continue
    if whole.constNames.any held.contains then
      let own := files.mapIdx fun part _ => folder / s!"{place}.{part}"
      saveModuleDataParts module (own.zip (parts.map (without held)))
      copies := copies.insert module (.ofArrays #[own, ← codeFiles file])
    held := whole.constNames.foldl .insert held
  return copies

/-! ## Names -/

@[extern "lean_ir_find_env_decl"]
opaque findDeclaration (env : Environment) (name : Name) : Option Decl

structure Names where
  env : Environment
  /-- The modules that hold a name, where there are several. -/
  owners : Std.HashMap Name (Array Nat) := {}
  /-- Of each module, which owners it sees. -/
  seen : Array (Std.HashSet Nat) := #[]
  /-- The owner and the name there of what has a name of its own in the program. -/
  origins : Std.HashMap Name (Nat × Name) := {}

/-- The program's name for what a module holds under a name that others hold too. -/
def ownedName (owner : Nat) (name : Name) : Name := .num `module owner ++ name

/-- What a module means by a name. -/
def Names.meant (names : Names) (module : Nat) (name : Name) : Name :=
  match names.owners[name]?.bind (·.find? (names.seen.getD module {}).contains) with
  | some owner => ownedName owner name
  | none => name

/-- The name as it is written in its module. -/
def Names.written (names : Names) (name : Name) : Name := (names.origins[name]?.map (·.2)).getD name

partial def bodyWith (meant : Name → Name) : FnBody → FnBody
  | .vdecl x type value rest =>
    let value := match value with
      | .fap function arguments => .fap (meant function) arguments
      | .pap function arguments => .pap (meant function) arguments
      | other => other
    .vdecl x type value (bodyWith meant rest)
  | .jdecl point params value rest => .jdecl point params (bodyWith meant value) (bodyWith meant rest)
  | .case type x valueType cases => .case type x valueType (cases.map (·.modifyBody (bodyWith meant)))
  | body => if body.isTerminal then body else body.setBody (bodyWith meant body.body)

def declarationWith (meant : Name → Name) : Decl → Decl
  | .fdecl name params type body info => .fdecl (meant name) params type (bodyWith meant body) info
  | .extern name params type data => .extern (meant name) params type data

def Names.declaration? (names : Names) (name : Name) : Option Decl :=
  let { env, owners, origins, .. } := names
  if owners.isEmpty then findDeclaration env name else
  match origins[name]? with
  | some (owner, written) =>
    (declMapExt.getModuleIREntries env owner).find? (·.name == written) |>.map (declarationWith (names.meant owner))
  | none => do
    if owners.contains name then none
    let found ← findDeclaration env name
    return (env.getModuleIdxFor? name).elim found fun module => declarationWith (names.meant module) found

/-- One package has one function of a name, as its symbols have only the package beside it. -/
def Names.checked (names : Names) : IO Names := do
  for (name, owners) in names.owners do
    let packages := owners.map fun owner =>
      if ownRoot.isPrefixOf names.env.header.modules[owner]!.module then some ownRoot.toString else names.env.getModulePackageByIdx? owner
    for package in packages, place in 0...packages.size do
      if (packages.extract 0 place).contains package then
        throw <| IO.userError s!"duplicate symbol: {name.mangle (mkPackageSymbolPrefix package)}"
  return names

/-- The names of an environment; `isApart`: whether modules in it may hold the same one. -/
def namesOf (env : Environment) (isApart : Bool) : IO Names := do
  unless isApart do return { env }
  let mut holders : Std.HashMap Name (Array Nat) := {}
  for index in 0...env.header.modules.size do
    for declaration in declMapExt.getModuleIREntries env index do
      holders := holders.alter declaration.name fun known => some ((known.getD #[]).push index)
  let owners := holders.filter fun _ modules => modules.size > 1
  let mut origins := {}
  let mut areOwners : Std.HashSet Nat := {}
  for (name, modules) in owners do
    for owner in modules do
      origins := origins.insert (ownedName owner name) (owner, name)
      areOwners := areOwners.insert owner
  -- a module comes after those that it imports
  let mut seen : Array (Std.HashSet Nat) := #[]
  for data in env.header.moduleData, index in 0...env.header.moduleData.size do
    let mut own : Std.HashSet Nat := if areOwners.contains index then {index} else {}
    for imported in data.imports do
      if let some place := env.getModuleIdx? imported.module then own := own.union (seen.getD place {})
    seen := seen.push own
  Names.checked { env, owners, seen, origins }

/-- The names in the modules asked for and in all that they bring with them, `modules`. -/
def importedNames (folders : Folders) (asked modules : Array Name) : IO Names := do
  let imports := asked.map fun module => { module }
  let files ← filesApart folders modules
  try namesOf (← importModules imports {} (arts := files)) (isApart := false)
  catch error => IO.FS.withTempDir fun folder => do
    let copies ← copiesApart folders folder modules
    if copies.isEmpty then throw error
    let files := copies.foldl (init := files) (·.insert · ·)
    namesOf (← importModules imports {} (arts := files)) (isApart := true)

end Backend
