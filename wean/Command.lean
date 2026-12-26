import Lean
import wean.Runtime.Note
import wean.ImageMaker
import Certificates.Elaborate

/-!
The command `wean`, which takes what `lean` takes (`lean/src/util/shell.cpp`) and runs Lean's own shell on wean's kernel
and runtime. Where the shell would write C stands wean's note (`Runtime/Note.lean`). With certificates, which only a switch
of wean's own gives, theorems are taken from them (notes/certificates-in-lean.md). Another switch makes the image of a package (notes/package-image.md).
-/

namespace Command

/-! The shell is Lean's own (`lean/src/Lean/Shell.lean`), which keeps these to itself and to its caller in C++. -/

opaque Kept : NonemptyType
/-- What the switches ask for. -/
def ShellOptions := Kept.type
instance : Nonempty ShellOptions := Kept.property

@[extern "lean_shell_options_mk"] opaque noOptions (_ : Unit) : ShellOptions
/-- An error is the exit code. -/
@[extern "lean_shell_options_process"]
opaque ShellOptions.process (options : ShellOptions) (letter : Char) (value : Option String) : EIO UInt32 ShellOptions
@[extern "lean_shell_options_get_run"] opaque ShellOptions.isRun (options : ShellOptions) : Bool
@[extern "lean_shell_main"] opaque shell (arguments : List String) (options : ShellOptions) : IO UInt32
@[extern "lean_init_search_path"] opaque initSearchPath : IO Unit
@[extern "lean_enable_initializer_execution"] opaque enableInitializers : BaseIO Unit
@[extern "lean_set_initializing"] opaque setInitializing (initializing : Bool) : BaseIO Unit

inductive Takes where
  | nothing | value
  /-- A value that may be left out, and is then not taken from the next word. -/
  | optional
  deriving BEq

structure Switch where
  /-- By which the shell knows it. -/
  letter : Char
  long : Option String := none
  isShort : Bool := true
  takes : Takes := .nothing

def switches : List Switch := [
  { letter := 'v', long := "version" }, { letter := 'h', long := "help" }, { letter := 'g', long := "githash" },
  { letter := 'V', long := "short-version" }, { letter := 'r', long := "run" }, { letter := 'd', long := "deps" },
  { letter := 'q', long := "quiet" }, { letter := 'P', long := "profile" }, { letter := 'e', long := "exitOnPanic" },
  { letter := 'I', long := "stdin", isShort := false }, { letter := 'a', long := "stats" },
  { letter := 'O', long := "src-deps", isShort := false }, { letter := 'N', long := "deps-json", isShort := false },
  { letter := 'f', long := "features", isShort := false }, { letter := 'J', long := "json", isShort := false },
  { letter := 'S', long := "server", isShort := false }, { letter := 'W', long := "worker", isShort := false },
  { letter := 'x', long := "print-prefix", isShort := false }, { letter := 'L', long := "print-libdir", isShort := false },
  { letter := 'o', long := "o", takes := .value }, { letter := 'i', long := "i", takes := .value },
  { letter := 'c', long := "c", takes := .value }, { letter := 'b', long := "bc", takes := .value },
  { letter := 'D', takes := .value }, { letter := 'R', long := "root", takes := .value },
  { letter := 'M', long := "memory", takes := .value }, { letter := 'T', long := "timeout", takes := .value },
  { letter := 't', long := "trust", takes := .value }, { letter := 'j', long := "threads", takes := .value },
  { letter := 's', long := "tstack", takes := .value }, { letter := 'p', long := "plugin", takes := .value },
  { letter := 'E', long := "error", takes := .value }, { letter := 'Y', long := "incr-save", takes := .value },
  { letter := 'Z', long := "incr-load", takes := .value }, { letter := 'H', long := "incr-header-save", takes := .value },
  { letter := 'l', long := "load-dynlib", isShort := false, takes := .value },
  { letter := 'u', long := "setup", isShort := false, takes := .value }]

/-- wean's own, of which the shell never hears. They have to be written in full: what Lean takes for short still is. -/
inductive Own where
  | certificates | ownCertificates | benevolent | allowAxiom | writeCertificates | writeImage

def ownSwitches : List (String × Own) :=
  [("certificates", .certificates), ("own-certificates", .ownCertificates), ("benevolent", .benevolent), ("allow-axiom", .allowAxiom),
    ("write-certificates", .writeCertificates), ("write-image", .writeImage)]

def Own.takes : Own → Takes
  | .benevolent => .nothing
  | _ => .value

/-- Those whose long form may stand without a value. -/
def optionalWhenLong : List Char := ['o', 'i', 'T', 'c', 'b']

/-- By its long name, of which so much is enough as no other begins with (C's `getopt_long`). -/
def ofName (name : String) : Except String Switch :=
  match switches.find? (·.long == some name), switches.filter (·.long.any (·.startsWith name)) with
  | some switch, _ | none, [switch] => .ok switch
  | none, [] => .error s!"unrecognized option `--{name}'"
  | none, _ => .error s!"option `--{name}' is ambiguous"

/-- What the shell takes for a switch that it does not know, and says so. -/
def unknown : Char := '?'

inductive Given where
  | switch (letter : Char) (value : Option String := none)
  | own (switch : Own) (value : Option String := none)
  | wrong (fault : String)

/-- The switches of a word, and what is left of the words after it. A value stands in the same word or in the next one. -/
def ofWord (word : String) (rest : List String) : List Given × List String := Id.run do
  if word.startsWith "--" then
    let (name, value) := match (word.drop 2).toString.splitOn "=" with
      | [name] => (name, none)
      | name :: values => (name, some ("=".intercalate values))
      | [] => ("", none)
    if let some switch := ownSwitches.lookup name then
      return match switch.takes, value, rest with
        | .nothing, none, _ => ([.own switch], rest)
        | .nothing, some _, _ => ([.wrong (needless name)], rest)
        | _, some value, _ => ([.own switch value], rest)
        | _, none, value :: rest => ([.own switch value], rest)
        | _, none, [] => ([.wrong (needed name)], [])
    match ofName name, value with
    | .error fault, _ => ([.wrong fault], rest)
    | .ok { letter, takes := .nothing, .. }, none => ([.switch letter], rest)
    | .ok { takes := .nothing, .. }, some _ => ([.wrong (needless name)], rest)
    | .ok { letter, .. }, some value => ([.switch letter value], rest)
    | .ok { letter, .. }, none =>
      if optionalWhenLong.contains letter then ([.switch letter], rest)
      else fromNext letter (needed name)
  else letters (word.drop 1).toString.toList
where
  needed (name : String) := s!"option `--{name}' requires an argument"
  needless (name : String) := s!"option `--{name}' doesn't allow an argument"
  fromNext (letter : Char) (fault : String) : List Given × List String :=
    match rest with
    | value :: rest => ([.switch letter value], rest)
    | [] => ([.wrong fault], [])
  letters : List Char → List Given × List String
    | [] => ([], rest)
    | letter :: more =>
      match switches.find? fun switch => switch.isShort && switch.letter == letter with
      | none => let (others, rest) := letters more; (.wrong s!"invalid option -- {letter}" :: others, rest)
      | some { takes := .nothing, .. } => let (others, rest) := letters more; (.switch letter :: others, rest)
      | some _ =>
        if more.isEmpty then fromNext letter s!"option requires an argument -- {letter}"
        else ([.switch letter (String.ofList more)], rest)

/-- What the shell gets, and what it was asked for besides the C, which it never hears of. -/
structure Asked where
  options : ShellOptions := noOptions ()
  files : Array String := #[]
  /-- The values of these letters, the last one counts. -/
  code : Option String := none
  olean : Option String := none
  setup : Option String := none
  root : Option String := none
  certificates : Option String := none
  /-- Those that the reader has written, which need no signature. -/
  ownCertificates : Option String := none
  takesBenevolent : Bool := false
  allowed : List Lean.Name := []
  certificatesToWrite : Option String := none
  /-- The module of which, with all that it imports, an image is made (`ImageMaker.lean`). -/
  imageToWrite : Option Lean.Name := none

def complain [ToString α] (fault : α) : BaseIO Unit := (IO.eprintln fault).catchExceptions fun _ => pure ()

def Asked.process (asked : Asked) (letter : Char) (value : Option String) : EIO UInt32 Asked := do
  if let ('c', some file) := (letter, value) then return { asked with code := some file }
  let asked := match letter with
    | 'o' => { asked with olean := value }
    | 'u' => { asked with setup := value }
    | 'R' => { asked with root := value }
    | _ => asked
  return { asked with options := ← asked.options.process letter value }

def Asked.take (asked : Asked) : Given → EIO UInt32 Asked
  | .switch letter value => asked.process letter value
  | .own .certificates value => return { asked with certificates := value }
  | .own .ownCertificates value => return { asked with ownCertificates := value }
  | .own .benevolent _ => return { asked with takesBenevolent := true }
  | .own .allowAxiom value => return { asked with allowed := (value.map (·.toName)).toList ++ asked.allowed }
  | .own .writeCertificates value => return { asked with certificatesToWrite := value }
  | .own .writeImage value => return { asked with imageToWrite := value.map (·.toName) }
  | .wrong fault => do
    complain s!"lean: {fault}"
    asked.process unknown none

/-- Reads the switches, wherever they stand; `--run` takes the file from the next word, whatever stood before it, and all
behind that belongs to the program. -/
partial def read (asked : Asked) : List String → EIO UInt32 Asked
  | [] => return asked
  | "--" :: rest => return { asked with files := asked.files ++ rest }
  | word :: rest => do
    if !word.startsWith "-" || word == "-" then return ← read { asked with files := asked.files.push word } rest
    let (given, rest) := ofWord word rest
    let mut asked := asked
    for one in given do
      asked ← asked.take one
      if asked.options.isRun then return { asked with files := rest.toArray }
    read asked rest

/-- The module that is compiled, with its package. -/
def Asked.module (asked : Asked) : IO (Lean.Name × Option Lean.PkgId) := do
  if let some setup := asked.setup then
    let setup ← Lean.ModuleSetup.load setup
    return (setup.name, setup.package?)
  let some (file : String) := asked.files[0]? | throw (IO.userError "-c needs a file")
  return (← Lean.moduleNameOfFileName file (asked.root.map System.FilePath.mk), none)

/-- The files that a note tells of go beside it if nobody asks for them elsewhere. -/
def Asked.withOlean (asked : Asked) : EIO UInt32 Asked := do
  let (some note, none) := (asked.code, asked.olean) | return asked
  let made : IO System.FilePath := do
    let olean := Lean.modToFilePath (note ++ ".module") (← asked.module).1 "olean"
    if let some folder := olean.parent then IO.FS.createDirAll folder
    return olean
  match ← made.toBaseIO with
  | .ok olean => asked.process 'o' olean.toString
  | .error error =>
    complain error
    throw 1

/-- The note in the place of the C that was asked for, once the module is written. -/
def Asked.writeNote (asked : Asked) : IO Unit := do
  let (some note, some olean) := (asked.code, asked.olean) | return
  let (module, package?) ← asked.module
  Note.write note module package? olean (← Lean.searchPathRef.get)

/-! ## Certificates -/

/-- What tells this wean from every other: the stamp of its library, the first text of the index behind the eight bytes of its
length. -/
def ownStamp : IO String := do
  let index ← IO.FS.Handle.mk ((← IO.appDir) / ".." / "library.index") .read
  let size := (← index.read 8).toUInt64LE!
  return String.fromUTF8! (← index.read size.toUSize)

/-- The places of certificates, each with whether they are the reader's own. -/
def Asked.places (asked : Asked) : List (Bool × String) :=
  asked.certificates.toList.map (false, ·) ++ asked.ownCertificates.toList.map (true, ·)

def Asked.useCertificates (asked : Asked) : IO Unit := do
  let places := asked.places
  if places.isEmpty && asked.certificatesToWrite.isNone then return
  if asked.options.isRun || asked.files.size != 1 then
    throw (.userError "certificates are for one file that is read, not for --run, --stdin or --server")
  asked.certificatesToWrite.forM (Certificates.Given.assertWritable ·)
  let given ← places.mapM fun (isOwn, place) => Certificates.Given.ofPath isOwn asked.takesBenevolent place
  let given? := if places.isEmpty then none else some given.toArray.flatten
  let setup? ← asked.setup.mapM (Lean.ModuleSetup.load ·)
  let file := asked.files[0]!
  let imports := (setup?.bind (·.imports?)).getD (← Lean.parseImports' (← IO.FS.readFile file) file).imports
  -- one file holds all that the command runs, the kernel and what calls it
  let writer? ← asked.certificatesToWrite.mapM fun _ => return ← Certificates.Running.start s!"wean {← ownStamp}" #[(← IO.appPath).addExtension "cwasm"]
  Certificates.settings.set { given?, allowed := asked.allowed, writer?, imports, artifacts := (setup?.map (·.importArts)).getD {} }

/-- Adds the records of what this run has proven to the file, those that are not in it. -/
def writeCertificates (file : System.FilePath) : IO Unit := do
  let some writer := (← Certificates.settings.get).writer? | return
  let found ← match ← (Certificates.newRecords writer.checker).toBaseIO with
    | .ok found => pure found
    | .error fault =>
      complain s!"wean: no certificates written, the kernel refuses the file: {fault}"
      return
  let there? ← if ← file.pathExists then some <$> Certificates.Given.ofFile file else pure none
  let mut written : Std.HashSet String := {}
  let mut records := #[]
  for (name, result) in found do
    match result with
    | .error reason => complain s!"wean: no certificate of {name}: {reason}"
    | .ok record =>
      let isThere := (Certificates.Digest.ofString? record.statement).any fun statement => there?.any fun there => !(there.find statement).isEmpty
      if isThere || written.contains record.statement then continue
      written := written.insert record.statement
      records := records.push record
  writer.assertStill
  let text := String.join (records.toList.map (·.line ++ "\n"))
  (← IO.FS.Handle.mk file .append).putStr text
  complain s!"wean: {records.size} certificates written to {file}"

/-- The same command line, but nothing is taken from certificates. -/
partial def withoutCertificates : List String → List String
  | [] => []
  | "--" :: rest => "--" :: rest
  | word :: rest => match ofWord word rest with
    | ([.own .writeCertificates (some value)], rest) => s!"--write-certificates={value}" :: withoutCertificates rest
    | ([.own ..], rest) => withoutCertificates rest
    | _ => word :: withoutCertificates rest

/-- Runs Lean's shell. What it says with certificates is kept until it has succeeded: a proof that is an axiom does not
compute, and names nothing that its proof has named, so an error may be the certificates' fault. The file is then read once
more by a wean without them, whose answer is Lean's. -/
def Asked.elaborate (asked : Asked) (arguments : List String) : IO UInt32 := do
  let shell := Command.shell asked.files.toList asked.options
  if asked.places.isEmpty then return ← shell
  let output ← IO.mkRef {}
  let before ← IO.setStdout (.ofBuffer output)
  let code ← try shell finally discard (IO.setStdout before)
  let taken ← Certificates.taken.get
  let count := taken.size
  if code == 0 || count == 0 then
    before.write (← output.get).data
    before.flush
    complain s!"wean: {count} proofs taken from certificates{if count == 0 then "" else ", "}{Certificates.Voucher.wordsOf taken}"
    return code
  complain s!"wean: errors with {count} proofs taken from certificates; all are proven now. As taken: {Certificates.Voucher.wordsOf taken}"
  let child ← IO.Process.spawn { cmd := (← IO.appPath).toString, args := (withoutCertificates arguments).toArray }
  -- it has written all that was asked for
  IO.Process.exit (← child.wait).toUInt8

/-- So many modules are named; a library without its proofs has thousands. -/
def NAMED := 5

/-- A file that fails on imported theorems from certificates cannot prove these itself. -/
def tellOfImports : IO Unit := do
  let modules ← Certificates.importedReserved
  unless modules.isEmpty do
    complain s!"wean: theorems from certificates, whose proofs do not compute, are in {", ".intercalate ((modules.take NAMED).map toString)}{if modules.length > NAMED then s!" and {modules.length - NAMED} more" else ""}"

/-- An image is made alone, or not at all. -/
unsafe def Asked.writeImage (asked : Asked) (module : Lean.Name) : IO Unit := do
  unless asked.files.isEmpty && !asked.options.isRun do throw (.userError "--write-image makes an image and reads no file besides")
  ImageMaker.ofModule module

end Command

unsafe def main (arguments : List String) : IO UInt32 := do
  Command.initSearchPath
  Certificates.install
  Command.enableInitializers
  -- the plugins among the switches add to what an environment holds
  Command.setInitializing true
  let read ← (Command.read {} arguments >>= (·.withOlean)).toBaseIO
  Command.setInitializing false
  match read with
  | .ok asked => do
    let code ← try
        if let some module := asked.imageToWrite then
          asked.writeImage module
          return 0
        asked.useCertificates
        asked.elaborate arguments
      catch error =>
        Command.complain error
        return 1
    if code == 0 then
      asked.writeNote
      asked.certificatesToWrite.forM (Command.writeCertificates ·)
    else
      Command.tellOfImports
      if asked.certificatesToWrite.isSome then Command.complain "wean: no certificates written, the file has errors"
    -- a program that ran has its tasks still to finish, but nobody waits for those of the elaborator
    if asked.options.isRun then return code else IO.Process.exit code.toUInt8
  | .error code => return code
