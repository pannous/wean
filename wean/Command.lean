import Lean

/-!
The command `wean`, which takes what `lean` takes (`lean/src/util/shell.cpp`) and runs Lean's own shell on wean's kernel
and runtime.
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
@[extern "lean_enable_initializer_execution"] opaque enableInitializers : IO Unit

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

/-- What the shell takes for a switch that it does not know, and says so. -/
def unknown : Char := '?'

/-- A switch with its value. -/
abbrev Given := Char × Option String

/-- The switches of a word, and what is left of the words after it. A value stands in the same word or in the next one. -/
def ofWord (word : String) (rest : List String) : List Given × List String :=
  if word.startsWith "--" then
    let (name, value) := match (word.drop 2).toString.splitOn "=" with
      | [name] => (name, none)
      | name :: values => (name, some ("=".intercalate values))
      | [] => ("", none)
    match switches.find? (·.long == some name), value with
    | none, _ => ([(unknown, none)], rest)
    | some { letter, takes := .nothing, .. }, none => ([(letter, none)], rest)
    | some { takes := .nothing, .. }, some _ => ([(unknown, none)], rest)
    | some { letter, .. }, some value => ([(letter, value)], rest)
    | some { letter, .. }, none => if optionalWhenLong.contains letter then ([(letter, none)], rest) else fromNext letter
  else letters (word.drop 1).toString.toList
where
  fromNext (letter : Char) : List Given × List String :=
    match rest with
    | value :: rest => ([(letter, value)], rest)
    | [] => ([(unknown, none)], [])
  letters : List Char → List Given × List String
    | [] => ([], rest)
    | letter :: more =>
      match switches.find? fun switch => switch.isShort && switch.letter == letter with
      | none => let (others, rest) := letters more; ((unknown, none) :: others, rest)
      | some { takes := .nothing, .. } => let (others, rest) := letters more; ((letter, none) :: others, rest)
      | some _ => if more.isEmpty then fromNext letter else ([(letter, some (String.ofList more))], rest)

/-- Reads the switches, wherever they stand; after `--run <file>` all belongs to the program. -/
partial def read (options : ShellOptions) (files : Array String) : List String → EIO UInt32 (ShellOptions × List String)
  | [] => return (options, files.toList)
  | "--" :: rest => return (options, files.toList ++ rest)
  | word :: rest => do
    if !word.startsWith "-" || word == "-" then return ← read options (files.push word) rest
    let (given, rest) := ofWord word rest
    let mut options := options
    for (letter, value) in given do
      options ← options.process letter value
      if options.isRun then return (options, files.toList ++ rest)
    read options files rest

end Command

def main (arguments : List String) : IO UInt32 := do
  Command.initSearchPath
  Command.enableInitializers
  match ← (Command.read (Command.noOptions ()) #[] arguments).toBaseIO with
  | .ok (options, files) => Command.shell files options
  | .error code => return code
