import Lean
import Runtime.Note

/-!
The command `wean`, which takes what `lean` takes (`lean/src/util/shell.cpp`) and runs Lean's own shell on wean's kernel
and runtime. Where the shell would write C stands wean's note (`Runtime/Note.lean`).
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
  | wrong (fault : String)

/-- The switches of a word, and what is left of the words after it. A value stands in the same word or in the next one. -/
def ofWord (word : String) (rest : List String) : List Given × List String :=
  if word.startsWith "--" then
    let (name, value) := match (word.drop 2).toString.splitOn "=" with
      | [name] => (name, none)
      | name :: values => (name, some ("=".intercalate values))
      | [] => ("", none)
    match ofName name, value with
    | .error fault, _ => ([.wrong fault], rest)
    | .ok { letter, takes := .nothing, .. }, none => ([.switch letter], rest)
    | .ok { takes := .nothing, .. }, some _ => ([.wrong s!"option `--{name}' doesn't allow an argument"], rest)
    | .ok { letter, .. }, some value => ([.switch letter value], rest)
    | .ok { letter, .. }, none =>
      if optionalWhenLong.contains letter then ([.switch letter], rest)
      else fromNext letter s!"option `--{name}' requires an argument"
  else letters (word.drop 1).toString.toList
where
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
  Note.write note module package? olean

end Command

def main (arguments : List String) : IO UInt32 := do
  Command.initSearchPath
  Command.enableInitializers
  -- the plugins among the switches add to what an environment holds
  Command.setInitializing true
  let read ← (Command.read {} arguments >>= (·.withOlean)).toBaseIO
  Command.setInitializing false
  match read with
  | .ok asked => do
    let code ← try Command.shell asked.files.toList asked.options catch error =>
      Command.complain error
      return 1
    if code == 0 then asked.writeNote
    -- a program that ran has its tasks still to finish, but nobody waits for those of the elaborator
    if asked.options.isRun then return code else IO.Process.exit code.toUInt8
  | .error code => return code
