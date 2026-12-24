import Certificates.Record
/-! Records for the theorems of compiled modules. The modules are laid on one environment in the order of their imports. The constants of a
module that is asked for are checked by the kernel this program runs on, the others are taken as they are: they are another run's to check, and
the state of each module says whether it was the same module.

Of a module that is not asked for only the public part stays in memory, as Lean itself imports it. What lies below its hidden bodies and its
proofs is read once, and kept as fingerprints and axioms. -/
open Lean System
namespace Certificates.Library

structure Module where
  name : Name
  files : Array FilePath
  isModule : Bool
  imports : Array Import
  /-- those of its public part -/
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
    let (data, _) ← readModuleData files[0]!
    let imports := data.imports.map (·.module)
    let mut (states, modules) := state
    for i in imports do (states, modules) ← visit i (states, modules)
    let own ← stateOf files name (imports.map states.get!)
    return (states.insert name own, modules.push { name, files, isModule := data.isModule, imports := data.imports, constants := data.constants, state := own })

/-- The kernel's own way to add a constant that is already checked. -/
@[extern "lean_environment_add"] opaque addAsItIs (env : Kernel.Environment) (info : ConstantInfo) : Kernel.Environment

def given (what : String) (e : Except Kernel.Exception α) : IO α := match e with
  | .ok a => return a
  | .error e => do throw <| .userError s!"{what}: {← (e.toMessageData {}).toString}"

structure State where
  env : Kernel.Environment
  table : Table := {}
  rests : Rests := {}
  /-- how a constant was declared, where the public part shows it as an axiom -/
  kinds : Std.HashMap Name ConstantKind := {}

/-- It holds nothing of the tables, so that they have one owner and grow in place. -/
def viewIn (env : Kernel.Environment) (kinds : Std.HashMap Name ConstantKind) : View := {
  find := env.find?
  declaredAs := fun c => kinds[c]? <|> .ofConstantInfo <$> env.find? c }

/-- The quotient is added by the kernel, as it has to know that it is there. -/
def lay (constants : Array ConstantInfo) (s : State) : IO State := do
  let mut env := s.env
  let mut quotient := false
  for info in constants do
    if info matches .quotInfo _ then quotient := true
    else if !(info.isUnsafe || info.isPartial) && (env.find? info.name).isNone then env := addAsItIs env info
  if quotient then env ← given "the quotient" (env.addDeclCore 0 0 .quotDecl none)
  return { s with env }

/-- A name that shares no memory with the module it comes from: its texts are written anew, and its numbers, of which a large one is an object. -/
def apart : Name → Name
  | .anonymous => .anonymous
  | .str p s => .str (apart p) (String.fromUTF8! s.toUTF8)
  | .num p i => .num (apart p) (i / 2 + (i - i / 2))

/-- What outlives a module's private part. -/
structure Remains where
  digests : Array (Name × Except String Digest)
  axioms : Array (Name × Except String (Array Name))
  kinds : Array (Name × ConstantKind)

/-- The axioms below every constant of a module, and the fingerprints of those that its public part hides or does not name. -/
@[noinline] def remains (constants : Array ConstantInfo) (s : State) : Remains := Id.run do
  let own : Std.HashMap Name ConstantInfo := constants.foldl (fun all info => all.insert info.name info) {}
  let view : View := {
    find := fun c => own[c]? <|> s.env.find? c
    declaredAs := fun c => .ofConstantInfo <$> own[c]? <|> (viewIn s.env s.kinds).declaredAs c
    known := (s.table[·]?)
    knownAxioms := (s.rests[·]?) }
  let mut table : Table := {}
  let mut rests : Rests := {}
  let mut kinds := #[]
  for info in constants do
    if info.isUnsafe || info.isPartial then continue
    rests := (((axiomsOf info.name).run.run view).run rests).2
    let shown := s.env.find? info.name
    if shown.isNone || (shown matches some (.axiomInfo _)) then
      table := (((constantFingerprint info.name).run.run view).run table).2
      if shown.isSome then kinds := kinds.push (apart info.name, ConstantKind.ofConstantInfo info)
  return {
    digests := table.toArray.map fun (c, d) => (apart c, d)
    axioms := rests.toArray.map fun (c, all) => (apart c, all.map (·.map apart))
    kinds }

def keep (r : Remains) (s : State) : State :=
  let { env, table, rests, kinds } := s
  { env
    table := r.digests.foldl (fun all (c, d) => all.insert c d) table
    rests := r.axioms.foldl (fun all (c, a) => all.insert c a) rests
    kinds := r.kinds.foldl (fun all (c, k) => all.insert c k) kinds }

/-- Runs with the constants of all parts of a module, and gives the regions back when nothing but them holds anything of it. -/
@[noinline] def visited (m : Module) (go : Array ConstantInfo → IO α) : IO (α × Array CompactedRegion) := do
  let parts ← readModuleDataParts m.files
  -- the last part, the most private one, holds all
  return (← go (parts.back?.map (·.1.constants) |>.getD #[]), parts.map (·.2))
/-- Their memory is given back unless they are to stay. -/
def withConstants (m : Module) (stay : Bool) (go : Array ConstantInfo → IO α) : IO α := do
  let (result, regions) ← visited m go
  unless stay do for region in regions.reverse do unsafe region.free
  return result

/-- Lays a module that another run checks: whole, or its public part. -/
def pass (m : Module) (whole : Bool) (s : State) : IO State := do
  if whole then withConstants m (stay := true) (lay · s) else
  let s ← lay m.constants s
  if !m.isModule then return s
  let r ← withConstants m (stay := false) fun constants => return remains constants s
  return keep r s

/-- The modules whose private parts have to be there for the kernel to check `mine`: those imported as `import all`, on and on, and all that
is below a file that is no `module`. -/
def opened (modules : Array Module) (mine : NameSet) : NameSet := Id.run do
  let mut all := mine
  let mut everything := {}
  for m in modules.reverse do
    if everything.contains m.name || mine.contains m.name && !m.isModule then
      all := all.insert m.name
      for i in m.imports do everything := NameSet.insert everything i.module
    else if all.contains m.name then for i in m.imports do if i.importAll then all := all.insert i.module
  return all

/-- What no certificate may rest on: gaps, and what the compiler says. -/
def FORBIDDEN_AXIOMS : List Name := [``sorryAx, ``Lean.ofReduceBool, ``Lean.ofReduceNat, ``Lean.trustCompiler]
/-- The part of a name by which native_decide and bv_decide call the axioms that they make. -/
def NATIVE_PART := "_native"
def isNative (c : Name) : Bool := c.components.contains (.mkSimple NATIVE_PART)
def isForbidden (c : Name) : Bool := FORBIDDEN_AXIOMS.contains c || isNative c

/-- What the certificate of a theorem says, or why it has none; `proven`: the name by which its proof was checked. -/
def certify (checker : Checker) (module : Name) (t : TheoremVal) (proven : Name := t.name) : StateT State Id (Except String Record) := fun { env, table, rests, kinds } =>
  let view := viewIn env kinds
  let (axioms, rests) := (axiomsOf proven).run.run view |>.run rests
  let make : ExceptT String FingerprintM Record := do
    let axioms ← axioms
    let named ← axioms.mapM fun c => return ({ name := toString c, fingerprint := toString (← constantFingerprint c) } : Axiom)
    if let some c := axioms.find? isForbidden then throw s!"rests on {if isNative c then NATIVE_PART else toString c}"
    let statement ← statementFingerprint t.levelParams t.type
    return { statement := toString statement, axioms := named, checkers := #[checker], places := #[{ name := toString t.name, module := toString module }] }
  let (made, table) := (make.run.run view).run table
  (made, { env, table, rests, kinds })

/-- Lean writes a lemma such as `f.congr_simp` into each module that needs it, so that two that do not import one another both declare it.
The proof here is another one than what stands under the name, and is checked by a name of its own. -/
def OWN_PROOF := `_own
def ownProof? (env : Kernel.Environment) (module : Name) (t : TheoremVal) : Option TheoremVal := do
  let standing ← env.find? t.name
  guard <| standing matches .thmInfo _ | .axiomInfo _
  guard <| standing.type == t.type && standing.levelParams == t.levelParams
  let name := OWN_PROOF ++ module ++ t.name
  return { t with name, all := [name] }

def outOf (folder : FilePath) (module : Name) : FilePath := folder / s!"{module}.records"

/-- Checks one module and writes its file, whole or not at all. -/
def write (folder : FilePath) (running : Running) (states : Std.HashMap Name Digest) (m : Module) (constants : Array ConstantInfo) (s : State) : IO (State × Summary) := do
  let start ← IO.monoMsNow
  let mut news : Std.HashMap Name ConstantInfo := {}
  let mut again : Std.HashMap Name TheoremVal := {}
  for info in constants do
    let own? := if let .thmInfo t := info then ownProof? s.env m.name t else none
    if let some own := own? then again := again.insert info.name own else news := news.insert info.name info
  let env ← s.env.replay news
  -- they may use what the module declares itself
  let env ← again.foldM (init := env) fun env name own => given s!"the proof of {name}" (env.addDeclCore 0 0 (.thmDecl own) none)
  let { env := _, table, rests, kinds } := s
  let (kernel, table) := (assertKernel.run.run (viewIn env kinds)).run table
  let mut s : State := { env, table, rests, kinds }
  IO.ofExcept (kernel.mapError fun e => IO.userError s!"{m.name}: {e}")
  let mut lines := ""
  let mut refused : Std.HashMap String Nat := {}
  let mut theorems := 0
  for info in constants do
    let .thmInfo t := info | continue
    theorems := theorems + 1
    let (made, after) := (certify running.checker m.name t (again[t.name]?.elim t.name (·.name))).run s
    s := after
    match made with
    | .ok record => lines := lines ++ record.line ++ "\n"
    | .error e => refused := refused.alter e fun n => some (n.getD 0 + 1)
  let summary : Summary := {
    module := toString m.name
    state := toString m.state
    imports := m.imports.map fun i => (toString i.module, toString (states.get! i.module))
    checker := running.checker
    theorems
    refused := refused.toArray
    milliseconds := (← IO.monoMsNow) - start }
  running.assertUntouched
  let file := outOf folder m.name
  let unfinished := file.addExtension "part"
  IO.FS.writeFile unfinished (lines ++ (toJson summary).compress ++ "\n")
  IO.FS.rename unfinished file
  return (s, summary)

/-- What the last line of a module's file says. -/
def summaryOf (file : FilePath) (lines : Array String) : Except IO.Error Summary := do
  let some last := lines.back? | throw <| .userError s!"{file} is empty"
  (Json.parse last >>= fromJson?).mapError fun e => .userError s!"{file} is not whole: {e}"

/-- Whether this module has its records already, by these very programs. -/
def isDone (folder : FilePath) (checker : Checker) (m : Module) : IO Bool := do
  let file := outOf folder m.name
  unless ← file.pathExists do return false
  match summaryOf file (← IO.FS.lines file) with
  | .ok summary => return summary.checker == checker && summary.state == toString m.state
  | .error _ => return false

/-- One part of the modules whose names begin with one of `of`: those that have no records yet. If the checker's files are others at the
end than at the start, none of them is left. -/
def run (folder : FilePath) (running : Running) (roots of : Array Name) (part parts : Nat) : IO Unit := do
  let start ← IO.monoMsNow
  let seconds : IO String := return s!"{((← IO.monoMsNow) - start) / 1000} s"
  let modules ← loadAll roots
  let states : Std.HashMap Name Digest := modules.foldl (fun all m => all.insert m.name m.state) {}
  let asked := modules.filter fun m => of.isEmpty || of.any (·.isPrefixOf m.name)
  let mut mine : NameSet := {}
  for h : i in [0:asked.size] do if i % parts == part - 1 && !(← isDone folder running.checker asked[i]) then mine := mine.insert asked[i].name
  let open_ := opened modules mine
  -- wean holds Lean's own library in its image: it costs no memory
  let library ← getLibDir (← findSysroot)
  IO.FS.createDirAll folder
  IO.println s!"{modules.size} modules, {mine.size} of {asked.size} to check, read in {← seconds}"
  try
    let mut s : State := { env := (← mkEmptyEnvironment).toKernelEnv }
    let mut passing := 0
    for m in modules do
      if mine.contains m.name then
        let before := s
        let (after, summary) ← withConstants m (stay := true) (write folder running states m · before)
        s := after
        IO.println s!"{summary.module}: {summary.theorems} theorems, {summary.refused.foldl (fun n r => n + r.2) 0} refused, {summary.milliseconds} ms"
        (← IO.getStdout).flush
      else
        let began ← IO.monoMsNow
        s ← pass m (open_.contains m.name || m.files[0]!.toString.startsWith library.toString) s
        passing := passing + (← IO.monoMsNow) - began
    IO.println s!"done in {← seconds}, {passing / 1000} s of them for modules of others; {s.table.size} fingerprints"
  finally
    try running.assertSame catch e =>
      for module in mine do if ← (outOf folder module).pathExists then IO.FS.removeFile (outOf folder module)
      throw e
end Certificates.Library
