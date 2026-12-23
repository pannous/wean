import Certificates.Record
/-! Records for the theorems of compiled modules. The modules are laid on one environment in the order of their imports. The constants of a
module that is asked for are checked by the kernel this program runs on, the others are taken as they are: they are another run's to check, and
the state of each module says whether it was the same module. -/
open Lean System
namespace Certificates.Library

structure Module where
  name : Name
  files : Array FilePath
  imports : Array Name
  constants : Array ConstantInfo
  /-- a sha256 over the sizes of its files and the states of its imports -/
  state : Digest
  deriving Inhabited

/-- The last line of a module's file: without it the file is not whole. -/
structure Summary where
  module : String
  state : String
  imports : Array (String × String)
  checker : Checker
  theorems : Nat
  /-- by the reason, how many theorems have no certificate -/
  refused : Array (String × Nat)
  milliseconds : Nat
  deriving ToJson, FromJson, Inhabited

def filesOf (module : Name) : IO (Array FilePath) := do
  let file ← findOLean module
  let above := [OLeanLevel.server, .private].map (·.adjustFileName file)
  return #[file] ++ (← above.filterM (·.pathExists)).toArray

def stateOf (files : Array FilePath) (name : Name) (imports : Array Digest) : IO Digest := do
  let sizes ← files.mapM fun file => return (← file.metadata).byteSize.toNat
  return hashed "module" (Write.list Digest.pushTo imports.toList ∘ Write.list Write.number sizes.toList ∘ Write.name name)

/-- The modules that the given ones import, directly or not, each after its own imports. -/
partial def loadAll (roots : Array Name) : IO (Array Module) := do
  let mut state : Std.HashMap Name Digest × Array Module := ({}, #[])
  for root in roots do state ← visit root state
  return state.2
where
  visit (name : Name) (state : Std.HashMap Name Digest × Array Module) : IO (Std.HashMap Name Digest × Array Module) := do
    if state.1.contains name then return state
    let files ← filesOf name
    -- the last part, the most private one, holds all
    let some (data, _) := (← readModuleDataParts files).back? | throw <| .userError s!"{name} has no files"
    let imports := data.imports.map (·.module)
    let mut (states, modules) := state
    for i in imports do (states, modules) ← visit i (states, modules)
    let own ← stateOf files name (imports.map states.get!)
    return (states.insert name own, modules.push { name, files, imports, constants := data.constants, state := own })

/-- The kernel's own way to add a constant that is already checked. -/
@[extern "lean_environment_add"] opaque addAsItIs (env : Kernel.Environment) (info : ConstantInfo) : Kernel.Environment

def given (what : String) (e : Except Kernel.Exception α) : IO α := match e with
  | .ok a => return a
  | .error e => do throw <| .userError s!"{what}: {← (e.toMessageData {}).toString}"

/-- The quotient is added by the kernel, as it has to know that it is there. -/
def lay (env : Kernel.Environment) (m : Module) : IO Kernel.Environment := do
  let mut env := env
  let mut quotient := false
  for info in m.constants do
    if info matches .quotInfo _ then quotient := true
    else if !(info.isUnsafe || info.isPartial) && (env.find? info.name).isNone then env := addAsItIs env info
  if quotient then env ← given "the quotient" (env.addDeclCore 0 0 .quotDecl none)
  return env

structure State where
  env : Kernel.Environment
  table : Table := {}
  rests : Rests := {}

/-- What the certificate of a theorem says, or why it has none. -/
def certify (checker : Checker) (module : Name) (t : TheoremVal) : StateT State Id (Except String Record) := fun s =>
  let find := s.env.find?
  let (axioms, rests) := (axiomsOf t.name).run.run find |>.run s.rests
  let view : View := { find }
  let make : ExceptT String FingerprintM Record := do
    let axioms ← axioms
    let named ← axioms.mapM fun c => return ({ name := toString c, fingerprint := toString (← constantFingerprint c) } : Axiom)
    for a in named do unless PLAIN_AXIOMS.any fun (name, fingerprint) => toString name == a.name && fingerprint == a.fingerprint do throw s!"rests on {a.name}"
    let statement ← statementFingerprint t.levelParams t.type
    return { statement := toString statement, axioms := named, checkers := #[checker], places := #[{ name := toString t.name, module := toString module }] }
  let (made, table) := (make.run.run view).run s.table
  (made, { s with table, rests })

def outOf (folder : FilePath) (module : Name) : FilePath := folder / s!"{module}.records"

/-- Checks one module and writes its file, whole or not at all. -/
def write (folder : FilePath) (checker : Checker) (states : Std.HashMap Name Digest) (m : Module) (s : State) : IO (State × Summary) := do
  let start ← IO.monoMsNow
  let env ← s.env.replay (m.constants.foldl (fun all info => all.insert info.name info) {})
  let mut s := { s with env }
  let (kernel, table) := (assertKernel.run.run { find := env.find? }).run s.table
  s := { s with table }
  IO.ofExcept (kernel.mapError fun e => IO.userError s!"{m.name}: {e}")
  let mut lines := ""
  let mut refused : Std.HashMap String Nat := {}
  let mut theorems := 0
  for info in m.constants do
    let .thmInfo t := info | continue
    theorems := theorems + 1
    let (made, after) := (certify checker m.name t).run s
    s := after
    match made with
    | .ok record => lines := lines ++ record.line ++ "\n"
    | .error e => refused := refused.alter e fun n => some (n.getD 0 + 1)
  let summary : Summary := {
    module := toString m.name
    state := toString m.state
    imports := m.imports.map fun i => (toString i, toString (states.get! i))
    checker
    theorems
    refused := refused.toArray
    milliseconds := (← IO.monoMsNow) - start }
  let file := outOf folder m.name
  let unfinished := file.addExtension "part"
  IO.FS.writeFile unfinished (lines ++ (toJson summary).compress ++ "\n")
  IO.FS.rename unfinished file
  return (s, summary)

/-- One part of the modules whose names begin with one of `of`: those that have no file yet. -/
def run (folder : FilePath) (checker : Checker) (roots of : Array Name) (part parts : Nat) : IO Unit := do
  let start ← IO.monoMsNow
  let seconds : IO String := return s!"{((← IO.monoMsNow) - start) / 1000} s"
  let modules ← loadAll roots
  let states : Std.HashMap Name Digest := modules.foldl (fun all m => all.insert m.name m.state) {}
  let asked := modules.filter fun m => of.isEmpty || of.any (·.isPrefixOf m.name)
  let mine : NameSet := (Array.range asked.size).foldl (fun all i => if i % parts == part - 1 then all.insert asked[i]!.name else all) {}
  IO.FS.createDirAll folder
  IO.println s!"{modules.size} modules, {mine.size} of {asked.size} in this part, read in {← seconds}"
  let mut s : State := { env := (← mkEmptyEnvironment).toKernelEnv }
  for m in modules do
    if !mine.contains m.name || (← (outOf folder m.name).pathExists) then s := { s with env := ← lay s.env m }
    else
      let (after, summary) ← write folder checker states m s
      s := after
      IO.println s!"{summary.module}: {summary.theorems} theorems, {summary.refused.foldl (fun n r => n + r.2) 0} refused, {summary.milliseconds} ms"
      (← IO.getStdout).flush
  IO.println s!"done in {← seconds}, {s.table.size} fingerprints"
end Certificates.Library
