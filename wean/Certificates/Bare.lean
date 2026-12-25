import Certificates.Elaborate
/-! A library without its proofs (notes/certificates-bare.md): its module files once more, where each theorem whose statement has a
certificate is proven by the axiom that stands for the certificate. So it takes less room, on the disk and in the memory of who imports it. The
statements are looked up here, once; who imports the copy trusts whoever made it, as with every module file.

It is made in steps as the survey is, each by a process of its own. -/
open Lean System
namespace Certificates.Bare

/-- The argument by which this program makes one step. -/
def STEP := "bare-step"
/-- Where Lean keeps for each constant that others see the axioms below it. -/
def AXIOMS_KEPT := "exportedAxiomsExt"
/-- The name of an extension may end in a number. -/
def isAxiomsKept : Name → Bool
  | .str _ last => last == AXIOMS_KEPT
  | _ => false
def MEGABYTE := 1000000
/-- What goes with a module's files and holds no proof. -/
def ENDINGS := ["ir.sig", "ir", "ilean"]

/-- What the steps before have found of the constants of their modules. -/
structure Found where
  next : Nat := 0
  /-- of those that rest on certificates, the axioms below them -/
  axioms : NameMap (Array Name) := {}
  /-- the propositions whose proofs may be computed with -/
  computing : NameSet := {}
  proofs : Nat := 0
  /-- of the proofs that stay, those that may be computed with -/
  needed : Nat := 0
  /-- for each proof that is a certificate now, whose word that is -/
  taken : Array Voucher := #[]
  bytesBefore : Nat := 0
  bytesAfter : Nat := 0
  deriving Inhabited

/-! ## Proofs that are computed with -/

/-- What a proposition says behind its variables. -/
partial def headOf : Expr → Expr
  | .forallE _ _ body _ | .lam _ _ body _ | .mdata _ body | .letE _ _ _ body _ => headOf body
  | e => e.getAppFn

/-- Whether data may be made from a proof by looking into it: the recursor goes into every universe, and there is something to find. The
kernel then needs the proof itself, as for `Acc` and `And`. -/
def isComputing (own : Name → Option ConstantInfo) (known : NameSet) : ConstantInfo → Bool
  | .inductInfo v =>
    let isProposition := headOf v.type matches .sort .zero
    let goesIntoAll := match own (mkRecName v.name) with
      | some (.recInfo r) => r.levelParams.length > v.levelParams.length && !r.k
      | _ => false
    let hasFields := v.ctors.any fun c => match own c with
      | some (.ctorInfo c) => c.numFields > 0
      | _ => false
    isProposition && goesIntoAll && hasFields
  | .defnInfo v => match headOf v.type, headOf v.value with
    | .sort .zero, .const c _ => known.contains c
    | _, _ => false
  | _ => false

/-! ## One module -/

/-- What is given, and by what a statement is known. -/
structure Source where
  given : Given
  sight : Sight

/-- The axiom for a theorem and what it rests on, if the theorem has a certificate. -/
def certificateOf (source : Source) (module : Name) (t : TheoremVal) (table : Table) : IO (Option (Voucher × AxiomVal × Array Name) × Table) := do
  let (digest, table) := ((statementFingerprint t.levelParams t.type).run.run source.sight.toView).run table
  let .ok statement := digest | return (none, table)
  let some (voucher, record) ← usable? source.sight source.given statement | return (none, table)
  let axiom_ : AxiomVal := { name := axiomName t.name module statement voucher, levelParams := t.levelParams, type := t.type, isUnsafe := false }
  return (some (voucher, axiom_, #[marker voucher] ++ record.axioms.map (·.name.toName)), table)

def withoutProof (axioms : NameMap (AxiomVal × Array Name)) (info : ConstantInfo) : List ConstantInfo := match info with
  | .thmInfo t => match axioms.find? t.name with
    | some (one, _) => [.thmInfo { t with value := .const one.name (one.levelParams.map .param) }, .axiomInfo one]
    | none => [info]
  | _ => [info]

/-- The entries that Lean keeps of the axioms, as they are now. -/
unsafe def withAxiomsUnsafe (axiomsNow : Name × Array Name → Array Name) (entries : Array EnvExtensionEntry) : Array EnvExtensionEntry :=
  entries.map fun entry => let (name, axioms) : Name × Array Name := unsafeCast entry; unsafeCast (name, axiomsNow (name, axioms))
@[implemented_by withAxiomsUnsafe] opaque withAxioms (axiomsNow : Name × Array Name → Array Name) (entries : Array EnvExtensionEntry) : Array EnvExtensionEntry

def bytesOf (files : Array FilePath) : IO Nat := files.foldlM (fun all file => return all + (← file.metadata).byteSize.toNat) 0

def fileIn (folder : FilePath) (module : Name) : FilePath := modToFilePath folder module "olean"

/-- Goes through a module, and writes it into the folder if `isAsked`. -/
def take (folder : FilePath) (given : Given) (facts : Array Library.Facts) (place : Nat) (m : Library.Module) (isAsked : Bool) (found : Found) : IO Found := do
  let parts := (← readModuleDataParts m.files).map (·.1)
  let some whole := parts.back? | throw <| .userError s!"{m.name} has no files"
  let own := Library.byName whole.constants
  let mut found := { found with next := place + 1 }
  for info in whole.constants do
    if isComputing (own[·]?) found.computing info then found := { found with computing := found.computing.insert info.name }
  unless isAsked do return found
  let fact c := if own.contains c then none else Library.factIn facts m.below c
  let sight : Sight := { find := (own[·]?), known := fun c => (·.digest) <$> fact c, isImported := fun c => !own.contains c
                         declaredAs := fun c => (·.kind) <$> fact c <|> .ofConstantInfo <$> own[c]? }
  let mut table : Table := {}
  let mut taken : NameMap (AxiomVal × Array Name) := {}
  for info in whole.constants do
    let .thmInfo t := info | continue
    found := { found with proofs := found.proofs + 1 }
    if let .const c _ := headOf t.type then if found.computing.contains c then
      found := { found with needed := found.needed + 1 }
      continue
    let (certificate?, after) ← certificateOf { given, sight } m.name t table
    table := after
    if let some (voucher, certificate) := certificate? then
      taken := taken.insert t.name certificate
      found := { found with taken := found.taken.push voucher }
  let certificates := taken.foldl (fun all _ (one, below) => all.insert one.name below) ({} : NameMap (Array Name))
  let bare := Library.byName (whole.constants.toList.flatMap (withoutProof taken)).toArray
  let before := found.axioms
  let view : View := {
    find := (bare[·]?)
    knownAxioms := fun c => .ok <$> (certificates.find? c <|> before.find? c) <|> (·.axioms) <$> fact c }
  let mut rests : Rests := {}
  let mut axiomsHere : NameMap (Array Name) := {}
  for info in whole.constants do
    let some now := bare[info.name]? | continue
    -- the kernel never sees an unsafe or partial function, yet Lean tells its axioms
    let (axioms, after) := if info.isUnsafe || info.isPartial then
        let named := match below view.find now with | .ok names => names.toList | .error _ => []
        (.ok (named.foldl (fun all c => match before.find? c <|> axiomsHere.find? c with | some more => joined all more | none => all) #[]), rests)
      else ((axiomsOf info.name).run.run view).run rests
    rests := after
    if let .ok axioms := axioms then if axioms.any isReserved then axiomsHere := axiomsHere.insert info.name axioms
  let here := axiomsHere
  let axiomsNow := fun (name, axioms) => match here.find? name with
    | some now => (joined axioms now).qsort Name.lt
    | none => axioms
  let written := parts.map fun data =>
    let constants := (data.constants.toList.flatMap (withoutProof taken)).toArray
    { data with constants, constNames := constants.map (·.name)
                entries := data.entries.map fun (name, entries) =>
                  (name, if isAxiomsKept name then withAxioms axiomsNow entries else entries) }
  let file := fileIn folder m.name
  if let some parent := file.parent then IO.FS.createDirAll parent
  let files := #[file, OLeanLevel.server.adjustFileName file, OLeanLevel.private.adjustFileName file]
  saveModuleDataParts m.name (files.zip written)
  found := { found with bytesBefore := found.bytesBefore + (← bytesOf m.files), bytesAfter := found.bytesAfter + (← bytesOf (files.extract 0 parts.size)) }
  for ending in ENDINGS do
    let beside := m.files[0]!.withExtension ending
    if ← beside.pathExists then IO.FS.writeBinFile (file.withExtension ending) (← IO.FS.readBinFile beside)
  return { found with axioms := here.foldl (fun all name axioms => all.insert name axioms) found.axioms }

/-! ## All modules -/

/-- What there is to do, for each step to read. -/
structure Task where
  folder : String
  /-- the modules whose names begin so are written; all if there are none -/
  of : Array Name
  certificates : Array String
  ownCertificates : Array String
  benevolent : Bool

def workOf (folder : FilePath) : FilePath := folder.addExtension "work"
def surveyOf (folder : FilePath) : FilePath := folder.addExtension "survey"
def TASK := "task"
def FOUND := "found"

/-- The next modules, by this process. -/
def step (work : FilePath) : IO Unit := do
  let task ← Library.Survey.loadAs Task (work / TASK)
  let survey := surveyOf task.folder
  let some start ← Library.Survey.startIn? survey | throw <| .userError s!"{survey} is not there"
  let (facts, _) ← Library.Survey.stepsIn survey
  let mut given : Given := #[]
  for file in task.certificates do given := given ++ (← Given.ofPath false task.benevolent file)
  for file in task.ownCertificates do given := given ++ (← Given.ofPath true task.benevolent file)
  let mut found ← Library.Survey.loadAs Found (work / FOUND)
  let mut bytes := 0
  while bytes < Library.Survey.STEP_BYTES do
    let some m := start.modules[found.next]? | break
    found ← take task.folder given facts found.next m (task.of.isEmpty || task.of.any (·.isPrefixOf m.name)) found
    bytes := bytes + (← bytesOf m.files)
  Library.Survey.save work FOUND found

/-- The modules below the roots without their proofs, in a folder that is not there yet. -/
def make (task : Task) (running : Running) (roots : Array Name) : IO Unit := do
  let folder : FilePath := task.folder
  if ← folder.pathExists then throw <| .userError s!"{folder} is there already"
  let (modules, _) ← Library.Survey.make (surveyOf folder) running.checker roots
  let work := workOf folder
  IO.FS.createDirAll work
  Library.Survey.save work TASK task
  Library.Survey.save work FOUND ({} : Found)
  let mut found : Found := {}
  while found.next < modules.size do
    let child ← IO.Process.spawn { cmd := (← IO.appPath).toString, args := #[STEP, work.toString] }
    let code ← child.wait
    if code != 0 then throw <| .userError s!"a step ended with {code}"
    found ← Library.Survey.loadAs Found (work / FOUND)
  let count := found.taken.size
  IO.println s!"{count} of {found.proofs} proofs are certificates now{if count == 0 then "" else ", "}{Voucher.wordsOf found.taken}"
  IO.println s!"{found.needed} stay because the kernel may compute with them, {found.proofs - found.needed - count} because they have no certificate that rests on Lean's axioms alone"
  IO.println s!"the module files take {found.bytesAfter / MEGABYTE} MB, before {found.bytesBefore / MEGABYTE} MB"

end Certificates.Bare
