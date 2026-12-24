import Certificates.Record
/-! Records for the theorems of compiled modules. The constants of a module that is asked for are checked by the kernel this program runs on, on
top of what they reach in other modules. Those are taken as they are: they are another run's to check, and the state of each module says whether
it was the same module.

First comes a survey of all modules (`Survey`): of every constant its fingerprint, the axioms below it and where it stands. With it a part of the
modules needs no more of the others than the constants that its own can reach, so its memory does not grow with the library. -/
open Lean System
namespace Certificates.Library

structure Module where
  name : Name
  files : Array FilePath
  isModule : Bool
  imports : Array Import
  /-- the modules that it imports, directly or not: a bit for the place of each in the order of imports -/
  below : Nat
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

/-- The place of each module. -/
def placesOf (modules : Array Module) : Std.HashMap Name Nat := modules.foldl (fun all m => all.insert m.name all.size) {}

/-- The modules that the given ones import, directly or not, each after its own imports, and all of them behind those that are there. -/
partial def loadAll (roots : Array Name) (there : Array Module := #[]) : IO (Array Module) := do
  let mut state : Std.HashMap Name Nat × Array Module := (placesOf there, there)
  for root in roots do state ← visit root state
  return state.2
where
  visit (name : Name) (state : Std.HashMap Name Nat × Array Module) : IO (Std.HashMap Name Nat × Array Module) := do
    if state.1.contains name then return state
    let files ← filesOf name
    let (data, _) ← readModuleData files[0]!
    let mut (places, modules) := state
    for i in data.imports do (places, modules) ← visit i.module (places, modules)
    let imported := data.imports.map fun i => places.get! i.module
    let own ← stateOf files name (imported.map (modules[·]!.state))
    let below := imported.foldl (fun all i => all ||| modules[i]!.below ||| 1 <<< i) 0
    return (places.insert name modules.size, modules.push { name, files, isModule := data.isModule, imports := data.imports, below, state := own })

/-- The kernel's own way to add a constant that is already checked. -/
@[extern "lean_environment_add"] opaque addAsItIs (env : Kernel.Environment) (info : ConstantInfo) : Kernel.Environment

def given (what : String) (e : Except Kernel.Exception α) : IO α := match e with
  | .ok a => return a
  | .error e => do throw <| .userError s!"{what}: {← (e.toMessageData {}).toString}"

/-- What is known of a constant without the module that declares it. -/
structure Fact where
  /-- the place of its module -/
  place : Nat
  /-- whether the public part of its module shows it -/
  isShown : Bool
  kind : ConstantKind
  digest : Except String Digest
  axioms : Except String (Array Name)

/-- Modules that do not import one another may declare the same name; in the order of their places. -/
abbrev Facts := Std.HashMap Name (List Fact)
def factsOf (all : Array Facts) (c : Name) : List Fact := all.toList.flatMap (·.getD c [])
/-- What a module that imports those of `below` knows of a constant. -/
def factIn (all : Array Facts) (below : Nat) (c : Name) : Option Fact := (factsOf all c).find? (below.testBit ·.place)

structure State where
  env : Kernel.Environment
  table : Table := {}
  rests : Rests := {}
  /-- of constants of other modules -/
  fact : Name → Option Fact := fun _ => none
  /-- of the module itself: what it declares stands before what another one declares under the same name -/
  own : Std.HashMap Name ConstantInfo := {}

/-- It holds nothing of the tables, so that they have one owner and grow in place. -/
def viewIn (env : Kernel.Environment) (fact : Name → Option Fact) (own : Std.HashMap Name ConstantInfo := {}) : View :=
  let find c := own[c]? <|> env.find? c
  let fact c := if own.contains c then none else fact c
  { find
    declaredAs := fun c => (·.kind) <$> fact c <|> .ofConstantInfo <$> find c
    known := fun c => (·.digest) <$> fact c
    knownAxioms := fun c => (·.axioms) <$> fact c }

/-- The quotient is added by the kernel, as it has to know that it is there. -/
def lay (constants : Array ConstantInfo) (env : Kernel.Environment) : IO Kernel.Environment := do
  let mut env := env
  let mut quotient := false
  for info in constants do
    if info matches .quotInfo _ then quotient := true
    else if !(info.isUnsafe || info.isPartial) && (env.find? info.name).isNone then env := addAsItIs env info
  if quotient then env ← given "the quotient" (env.addDeclCore 0 0 .quotDecl none)
  return env

/-- The constants of the first of these files of a module, its public part, and those of the last, its most private part, which holds all. What
was read stays. -/
def partsOf (files : Array FilePath) : IO (Array ConstantInfo × Array ConstantInfo) := do
  let parts ← readModuleDataParts files
  let constantsOf (part? : Option (ModuleData × CompactedRegion)) := part?.elim #[] (·.1.constants)
  return (constantsOf parts[0]?, constantsOf parts.back?)

/-- The constants of a module: of its public part, or of all its parts. -/
def constantsOf (m : Module) (whole : Bool) : IO (Array ConstantInfo) :=
  Prod.snd <$> partsOf (if whole then m.files else m.files.take 1)

def byName (constants : Array ConstantInfo) : Std.HashMap Name ConstantInfo := constants.foldl (fun all info => all.insert info.name info) {}

/-- The modules whose private parts the kernel may look into when it checks `mine`: those imported as `import all`, on and on, and all that is
below a file that is no `module`. -/
def opened (modules : Array Module) (mine : NameSet) : NameSet := Id.run do
  let mut all := mine
  let mut everything := {}
  for m in modules.reverse do
    if everything.contains m.name || mine.contains m.name && !m.isModule then
      all := all.insert m.name
      for i in m.imports do everything := NameSet.insert everything i.module
    else if all.contains m.name then for i in m.imports do if i.importAll then all := all.insert i.module
  return all

/-! ## The survey

It is made in steps, each by a process of its own: what it read is given back when it ends, whatever still points there. -/

namespace Survey

/-- How much of the modules' files one step reads. -/
def STEP_BYTES := 600000000
def MODULES := "modules"
/-- Under which name its files are written, whatever they hold. -/
def KEY := `survey

/-- What the first step finds, and one that comes with other roots: which modules there are. -/
structure Start where
  /-- by whom the survey is -/
  stamp : String
  modules : Array Module

def Start.covers (start : Start) (roots : Array Name) : Bool :=
  let places := placesOf start.modules
  roots.all places.contains

/-- The modules from the place that names the file up to `next`. -/
structure Step where
  next : Nat
  facts : Facts

def save (folder : FilePath) (name : String) (data : α) : IO Unit := do
  let unfinished := folder / s!"{name}.part"
  discard <| unsafe CompactedRegion.save unfinished KEY data #[] none
  IO.FS.rename unfinished (folder / name)
unsafe def loadUnsafe (α : Type) (file : FilePath) : IO α := return (← CompactedRegion.read (α := α) file #[]).1
@[implemented_by loadUnsafe] opaque loadAs (α : Type) (file : FilePath) : IO α


def startIn? (folder : FilePath) : IO (Option Start) := do
  if ← (folder / MODULES).pathExists then some <$> loadAs Start (folder / MODULES) else return none

/-- The steps that are done, and the place of the first module without. -/
partial def stepsIn (folder : FilePath) (done : Array Facts := #[]) (next : Nat := 0) : IO (Array Facts × Nat) := do
  let file := folder / toString next
  unless ← file.pathExists do return (done, next)
  let step ← loadAs Step file
  stepsIn folder (done.push step.facts) step.next

/-- What a module adds. Its constants are looked at with all its parts; what stands below it is known. -/
def factsOfModule (known : Array Facts) (place : Nat) (m : Module) : IO (Array (Name × Fact)) := do
  let (public_, constants) ← partsOf m.files
  let shown := public_.foldl (fun all info => all.insert info.name) ({} : NameHashSet)
  let own := byName constants
  let fact c := if own.contains c then none else factIn known m.below c
  let view : View := { find := (own[·]?), known := fun c => (·.digest) <$> fact c, knownAxioms := fun c => (·.axioms) <$> fact c }
  let mut table : Table := {}
  let mut rests : Rests := {}
  let mut found := #[]
  for info in constants do
    if info.isUnsafe || info.isPartial then continue
    let (axioms, after) := ((axiomsOf info.name).run.run view).run rests
    rests := after
    let (digest, after) := ((constantFingerprint info.name).run.run view).run table
    table := after
    found := found.push (info.name, { place, isShown := shown.contains info.name, kind := .ofConstantInfo info, digest, axioms })
  return found

/-- The next step, by this process. -/
def step (folder : FilePath) (stamp : String) (roots : Array Name) : IO Unit := do
  IO.FS.createDirAll folder
  let start := (← startIn? folder).getD { stamp, modules := #[] }
  unless start.covers roots do
    save folder MODULES { start with modules := ← loadAll roots start.modules }
    return
  let modules := start.modules
  let (known, first) ← stepsIn folder
  let mut facts : Facts := {}
  let mut next := first
  let mut bytes := 0
  while bytes < STEP_BYTES do
    let some m := modules[next]? | break
    for (name, fact) in ← factsOfModule (known.push facts) next m do facts := facts.alter name fun there => some (there.getD [] ++ [fact])
    for file in m.files do bytes := bytes + (← file.metadata).byteSize.toNat
    next := next + 1
  save folder (toString first) ({ next, facts } : Step)

/-- Whether each module is still the one that it was. -/
def stands (stamp : String) (start : Start) : IO Bool := do
  if start.stamp != stamp then return false
  let mut states : Std.HashMap Name Digest := {}
  for m in start.modules do
    let same ← try
        let files ← filesOf m.name
        return files == m.files && (← stateOf files m.name (m.imports.map (states.get! ·.module))) == m.state
      catch _ => pure false
    unless same do return false
    states := states.insert m.name m.state
  return true

/-- The argument by which this program makes one step. -/
def STEP := "survey-step"

/-- All modules below the roots and what is known of their constants. What is there already and still holds is not made again;
further roots add to it. -/
partial def make (folder : FilePath) (checker : Checker) (roots : Array Name) : IO (Array Module × Array Facts) := do
  let stamp := toString (hashed "survey" (Write.text (toJson checker).compress))
  if let some start := ← startIn? folder then unless ← stands stamp start do IO.FS.removeDirAll folder
  go stamp
where
  go (stamp : String) : IO (Array Module × Array Facts) := do
    let start? := (← startIn? folder).filter (·.covers roots)
    let some { modules, .. } := start? | stepBy stamp; go stamp
    let mut facts := #[]
    let mut next := 0
    while next < modules.size do
      let file := folder / toString next
      unless ← file.pathExists do stepBy stamp
      let step ← loadAs Step file
      facts := facts.push step.facts
      next := step.next
    return (modules, facts)
  stepBy (stamp : String) : IO Unit := do
    let child ← IO.Process.spawn { cmd := (← IO.appPath).toString, args := #[STEP, folder.toString, stamp] ++ roots.map toString }
    let code ← child.wait
    if code != 0 then throw <| .userError s!"a step of the survey ended with {code}"

end Survey

/-! ## What a part of the modules needs -/

/-- The constants that the kernel may ask for when it comes upon this one. -/
def neededBy (find : Name → Option ConstantInfo) (info : ConstantInfo) : List Name :=
  let named := match below find info with
    | .ok names => names.toList
    | .error _ => []
  named ++ match info with
    | .inductInfo v => v.all ++ v.ctors
    | .ctorInfo v => [v.induct]
    | .recInfo v => v.all
    | _ => []

/-- What stands ready for a part of the modules: the constants of its own, and of each other module those that they reach. -/
structure Ground where
  /-- of each place -/
  constants : Array (Array ConstantInfo)

/-- What is still to be looked for, at the place of the module that declares it. -/
structure Wanted where
  seen : NameHashSet := {}
  at_ : Array (Array Name)

/-- Goes down through the modules once: what a constant names stands in its own module or in one before it. A name of which nothing is known, or
which its module hides, is left out, and the kernel refuses what needs it. -/
def groundOf (modules : Array Module) (facts : Array Facts) (mine : NameSet) : IO Ground := do
  let isMine (place : Nat) := mine.contains modules[place]!.name
  let below := (Array.range modules.size).foldl (fun all i => if isMine i then all ||| modules[i]!.below ||| 1 <<< i else all) 0
  let open_ := opened modules mine
  let want (wanted : Wanted) (c : Name) : IO Wanted := do
    if wanted.seen.contains c then return wanted
    let wanted := { wanted with seen := wanted.seen.insert c }
    let there := (factsOf facts c).filter fun fact => below.testBit fact.place && (fact.isShown || open_.contains modules[fact.place]!.name)
    let first :: others := there | return wanted
    if let some other := others.find? (·.digest.toOption != first.digest.toOption) then
      throw <| .userError s!"{c} is one thing in {modules[first.place]!.name} and another in {modules[other.place]!.name}: they cannot be checked together"
    return { wanted with at_ := wanted.at_.modify first.place (·.push c) }
  let mut constants := .replicate modules.size #[]
  let mut wanted : Wanted := { at_ := .replicate modules.size #[] }
  for (c, _) in KERNEL_CONSTANTS do wanted ← want wanted c
  for back in [0:modules.size] do
    let place := modules.size - 1 - back
    let m := modules[place]!
    if isMine place then
      let all ← constantsOf m (whole := true)
      let own := byName all
      for info in all do
        -- another module may declare it too
        for c in info.name :: neededBy (own[·]?) info do wanted ← want wanted c
      constants := constants.set! place all
    else if !wanted.at_[place]!.isEmpty then
      let own := byName (← constantsOf m (open_.contains m.name))
      let mut found := #[]
      let mut i := 0
      -- it grows while its constants name others of the same module
      while i < wanted.at_[place]!.size do
        if let some info := own[wanted.at_[place]![i]!]? then
          found := found.push info
          for c in neededBy (own[·]?) info do wanted ← want wanted c
        i := i + 1
      constants := constants.set! place found
  return { constants }

/-- What no certificate may rest on: gaps, and what the compiler says. -/
def FORBIDDEN_AXIOMS : List Name := [``sorryAx, ``Lean.ofReduceBool, ``Lean.ofReduceNat, ``Lean.trustCompiler]
/-- The part of a name by which native_decide and bv_decide call the axioms that they make. -/
def NATIVE_PART := "_native"
def isNative (c : Name) : Bool := c.components.contains (.mkSimple NATIVE_PART)
def isForbidden (c : Name) : Bool := FORBIDDEN_AXIOMS.contains c || isNative c

/-- What the certificate of a theorem says, or why it has none. -/
def certify (checker : Checker) (module : Name) (t : TheoremVal) : StateT State Id (Except String Record) := fun { env, table, rests, fact, own } =>
  let view := viewIn env fact own
  let (axioms, rests) := (axiomsOf t.name).run.run view |>.run rests
  let make : ExceptT String FingerprintM Record := do
    let axioms ← axioms
    let named ← axioms.mapM fun c => return ({ name := toString c, fingerprint := toString (← constantFingerprint c) } : Axiom)
    if let some c := axioms.find? isForbidden then throw s!"rests on {if isNative c then NATIVE_PART else toString c}"
    let statement ← statementFingerprint t.levelParams t.type
    return { statement := toString statement, axioms := named, checkers := #[checker], places := #[{ name := toString t.name, module := toString module }] }
  let (made, table) := (make.run.run view).run table
  (made, { env, table, rests, fact, own })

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
def write (folder : FilePath) (running : Running) (states : Std.HashMap Name Digest) (place : Nat) (m : Module) (constants : Array ConstantInfo) (facts : Array Facts) (env : Kernel.Environment) :
    IO (Kernel.Environment × Summary) := do
  let start ← IO.monoMsNow
  let mut news : Std.HashMap Name ConstantInfo := {}
  let mut again := #[]
  for info in constants do
    let own? := if let .thmInfo t := info then ownProof? env m.name t else none
    if let some own := own? then again := again.push (info.name, own) else news := news.insert info.name info
  let env ← env.replay news
  -- they may use what the module declares itself
  let env ← again.foldlM (init := env) fun env (name, own) => given s!"the proof of {name}" (env.addDeclCore 0 0 (.thmDecl own) none)
  -- what the kernel knows by its name may come from any module before this one, also from one that it does not import
  let (kernel, _) := (assertKernel.run.run (viewIn env (factIn facts (1 <<< place - 1)))).run {}
  let mut s : State := { env, fact := factIn facts m.below, own := byName constants }
  IO.ofExcept (kernel.mapError fun e => IO.userError s!"{m.name}: {e}")
  let mut lines := ""
  let mut refused : Std.HashMap String Nat := {}
  let mut theorems := 0
  for info in constants do
    let .thmInfo t := info | continue
    theorems := theorems + 1
    let (made, after) := (certify running.checker m.name t).run s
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
  return (env, summary)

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

/-- Where the survey for a folder of records is kept: beside it, for it holds no records. -/
def surveyOf (folder : FilePath) : FilePath := folder.addExtension "survey"

/-- What the log says before each module; test/certificates/library.sh reads it. -/
def CHECKING := "checking "

/-- One part of the modules whose names begin with one of `of`: those that have no records yet. A part is a stretch in the order of imports, for
modules that stand together need the same others. `without` are left out:
the checker does not get through them, so what imports them takes them as it takes any module that is not its own to check. Each module is named
before it is checked, so the log of a process that ended tells where. If the checker's files are others at the end than at the start, none of
the records is left. -/
def run (folder : FilePath) (running : Running) (roots of without : Array Name) (part parts : Nat) : IO Unit := do
  let start ← IO.monoMsNow
  let seconds : IO String := return s!"{((← IO.monoMsNow) - start) / 1000} s"
  let (modules, facts) ← Survey.make (surveyOf folder) running.checker roots
  let states : Std.HashMap Name Digest := modules.foldl (fun all m => all.insert m.name m.state) {}
  let places := placesOf modules
  let below := roots.foldl (fun all root => let place := places.get! root; all ||| modules[place]!.below ||| 1 <<< place) 0
  let asked := (modules.zipIdx.filter fun (m, place) => below.testBit place && (of.isEmpty || of.any (·.isPrefixOf m.name))).map (·.1)
  let mut mine : NameSet := {}
  for h : i in [0:asked.size] do
    if i * parts / asked.size == part - 1 && !without.contains asked[i].name && !(← isDone folder running.checker asked[i]) then mine := mine.insert asked[i].name
  IO.FS.createDirAll folder
  IO.println s!"{modules.size} modules, {mine.size} of {asked.size} to check, surveyed in {← seconds}"
  (← IO.getStdout).flush
  try
    let ground ← groundOf modules facts mine
    let others := (modules.zip ground.constants).filter fun (m, constants) => !mine.contains m.name && !constants.isEmpty
    IO.println s!"they reach {others.foldl (fun n (_, constants) => n + constants.size) 0} constants in {others.size} other modules, found in {← seconds}"
    (← IO.getStdout).flush
    let mut env := (← mkEmptyEnvironment).toKernelEnv
    for (m, place) in modules.zipIdx, constants in ground.constants do
      if mine.contains m.name then
        IO.println s!"{CHECKING}{m.name}"
        (← IO.getStdout).flush
        let (after, summary) ← write folder running states place m constants facts env
        env := after
        IO.println s!"{summary.module}: {summary.theorems} theorems, {summary.refused.foldl (fun n r => n + r.2) 0} refused, {summary.milliseconds} ms"
        (← IO.getStdout).flush
      else env ← lay constants env
    IO.println s!"done in {← seconds}"
  finally
    try running.assertSame catch e =>
      for module in mine do if ← (outOf folder module).pathExists then IO.FS.removeFile (outOf folder module)
      throw e
end Certificates.Library
