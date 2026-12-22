import Runtime.World

/-!
Files and folders, their locks and rights, and the environment, by the functions of C that Lean's own runtime calls
(lean/src/runtime/io.cpp).
-/

namespace Runtime
open Backend.Layout

/-! ## The environment -/

@[export lean_io_getenv]
def variable? (name : Address) : BaseIO (Option String) := do
  let place ← C.getenv (textBytes name)
  if place == 0 then return none
  return some (valueAt (← textOfC place))

/-! ## Paths -/

/-- A text that stays the caller's. -/
def borrowed (text : Address) : BaseIO String := do
  keep text
  return valueAt text

/-- Gives a function of C the bytes of a path, which end where C takes them to end. -/
@[inline] def onPath (path : String) (call : Address → BaseIO α) : IO α := do
  if path.contains '\x00' then throw (.invalidArgument path 22 "string contains NUL bytes")
  placed path fun path => call (textBytes path)

@[inline] def onBorrowed (path : Address) (call : Address → BaseIO Address) : IO Unit := do
  let path ← borrowed path
  finished (← onPath path call) path

/-- The text that a function writes into the room it is given, if it gives any. -/
partial def textWritten (path : Option String) (call : Address → IO Wide) : IO String := do
  let text ← newText pathRoom 0 pathRoom
  let result ← (do
    if (← call (textBytes text)) == 0 then throwLastError path
    let bytes := textBytes text
    return (valueAt (← textOf bytes (← lengthFrom bytes 0)) : String) : IO String).toBaseIO
  drop text
  match result with
  | .ok text => return text
  | .error error => throw error
where
  lengthFrom (bytes size : Address) : BaseIO Address := do
    if (← load8 (bytes + size)) == 0 then return size else lengthFrom bytes (size + 1)

/-! ## Opening -/

def howToOpen (mode : IO.FS.Mode) (numbers : Numbers) : Wide :=
  let written := writesOnly ||| numbers.creates
  numbers.closesOnExec ||| match mode with
    | .read => readsOnly
    | .write => written ||| numbers.empties
    | .writeNew => written ||| numbers.empties ||| numbers.exclusive
    | .readWrite => readsAndWrites
    | .append => written ||| numbers.appends

/-- Rights that everybody has, as far as the user's mask leaves them: to read and write, and to enter a folder. -/
def rightsOfFile : Wide := 0o666
def rightsOfFolder : Wide := 0o777

def openFile (path : String) (mode : IO.FS.Mode) : IO Address := do
  let how := howToOpen mode (← numbers)
  let file ← onPath path fun place => C.open place how rightsOfFile
  finished file path
  return file

@[export lean_io_prim_handle_mk]
unsafe def openHandle (path : Address) (mode : IO.FS.Mode) : IO IO.FS.Handle := do
  handleOf (← openFile (← borrowed path) mode)

@[export lean_io_prim_handle_rewind]
def rewind (handle : Address) : IO Unit := do discard <| seek (← fileOf handle) 0 .start

/-- Cuts a file where it is read or written next. -/
@[export lean_io_prim_handle_truncate]
def truncate (handle : Address) : IO Unit := do
  let file ← fileOf handle
  finished (← C.ftruncate file.toUInt64 (← seek file 0 .here))

/-! ## Locks -/

/-- Whether the lock was free. -/
@[export lean_io_prim_handle_try_lock]
def tryLockFile (handle : Address) (alone : Bool) : IO Bool := do
  let result ← C.flock (← fileOf handle).toUInt64 ((if alone then lockAlone else lockShared) ||| lockAtOnce)
  if failed result && (← wouldWait) then return false
  finished result
  return true

/-- Another task may have the lock, so it is asked for until it is free. -/
@[export lean_io_prim_handle_lock]
def lockFile (handle : Address) (alone : Bool) : IO Unit :=
  askUntil do return if ← tryLockFile handle alone then some () else none

@[export lean_io_prim_handle_unlock]
def unlockFile (handle : Address) : IO Unit := do finished (← C.flock (← fileOf handle).toUInt64 lockNone)

/-! ## Files and folders by their path -/

@[export lean_chmod]
def setRights (path : Address) (rights : UInt32) : IO Unit := onBorrowed path (C.chmod · rights.toUInt64)
@[export lean_io_create_dir]
def createFolder (path : Address) : IO Unit := onBorrowed path (C.mkdir · rightsOfFolder)
@[export lean_io_remove_dir]
def removeFolder (path : Address) : IO Unit := onBorrowed path C.rmdir
@[export lean_io_remove_file]
def removeFile (path : Address) : IO Unit := onBorrowed path C.unlink

def onBoth (path target : String) (call : Address → Address → BaseIO Address) : IO Address := do
  if target.contains '\x00' then discard <| onPath target pure
  onPath path fun path => placed target fun target => call path (textBytes target)

@[export lean_io_rename]
def rename (path target : Address) : IO Unit := do
  let (path, target) := (← borrowed path, ← borrowed target)
  finished (← onBoth path target C.rename) s!"{path} and/or {target}"

@[export lean_io_hard_link]
def link (path target : Address) : IO Unit := do
  let (path, target) := (← borrowed path, ← borrowed target)
  finished (← onBoth path target C.link) path

/-! ### The state of a file -/

/-- The bits of a mode that say what a file is. -/
def fileType (mode : Address) : IO.FS.FileType :=
  match (mode &&& 0xf000).toUInt32 with
  | 0x4000 => .dir
  | 0x8000 => .file
  | 0xa000 => .symlink
  | _ => .other

def stateOf (path : String) (call : Address → Address → BaseIO Address) : IO IO.FS.Metadata := do
  let numbers ← numbers
  let room ← allocate (fieldsAt.toUSize + numbers.stateBytes) 0 0
  let state := room.past fieldsAt
  let timeOf (place : Address) : BaseIO IO.FS.SystemTime := do
    return { sec := .ofNat (← load64 place).toNat, nsec := (← load (place + 8)).toUInt32 }
  let result ← (do finished (← onPath path (call · state)) path : IO Unit).toBaseIO
  let found : IO.FS.Metadata := {
    accessed := ← timeOf (state + numbers.accessedAt), modified := ← timeOf (state + numbers.modifiedAt)
    byteSize := ← load64 (state + numbers.sizeAt)
    numLinks := ((← load (state + numbers.linksAt)) &&& numbers.linksMask).toUInt64
    type := fileType (← load (state + numbers.modeAt)) }
  release room
  match result with
  | .ok _ => return found
  | .error error => throw error

@[export lean_io_metadata]
def metadata (path : Address) : IO IO.FS.Metadata := do stateOf (← borrowed path) C.stat
@[export lean_io_symlink_metadata]
def linkMetadata (path : Address) : IO IO.FS.Metadata := do stateOf (← borrowed path) C.lstat

partial def entriesOf (path : String) (folder nameAt : Wide) (found : Array IO.FS.DirEntry) :
    BaseIO (Array IO.FS.DirEntry) := do
  let entry ← C.readdir folder
  if entry == 0 then return found
  let name : String := valueAt (← textOfC (entry + nameAt))
  entriesOf path folder nameAt (if name == "." || name == ".." then found else found.push ⟨path, name⟩)

@[export lean_io_read_dir]
def readFolder (path : Address) : IO (Array IO.FS.DirEntry) := do
  let path ← borrowed path
  let folder ← onPath path C.opendir
  if folder == 0 then throwLastError path
  let found ← entriesOf path folder (← numbers).entryNameAt #[]
  discard <| C.closedir folder
  return found

/-! ### Where the program is, and real paths -/

def currentFolder : IO String := textWritten none fun room => C.getcwd room pathRoom.toUInt64
@[export lean_io_current_dir] def currentDir : IO String := currentFolder
@[export lean_io_process_get_current_dir] def processDir : IO String := currentFolder
@[export lean_io_process_set_current_dir]
def setCurrentDir (path : Address) : IO Unit := onBorrowed path C.chdir

@[export lean_io_realpath]
def realPath (path : String) : IO String := textWritten path fun room => onPath path (C.realpath · room)

@[export lean_io_app_path]
def programPath : IO String := do
  let name ← pointerAt (← argumentsPlace)
  if name == 0 then throw (.userError "failed to locate application")
  realPath (valueAt (← textOfC name))

/-! ### Files for a while -/

/-- The folder for them, as `uv_os_tmpdir` finds it. -/
def temporaryFolder : BaseIO String := do
  for name in ["TMPDIR", "TMP", "TEMP", "TEMPDIR"] do
    if let some folder ← placed name variable? then
      return if folder.endsWith "/" && folder != "/" then (folder.dropEnd 1).toString else folder
  return "/tmp"

/-- Gives a function of C a path whose last letters it chooses; and what it gave, with the path. -/
def withNewName (call : Address → IO α) : IO (α × String) := do
  let folder ← temporaryFolder
  let path := folder ++ (if folder.endsWith "/" then "" else "/") ++ "tmp.XXXXXXXX"
  -- a copy that nobody else has, for it is written over
  let own ← textOf (textBytes (addressOf path)) path.utf8ByteSize.toUSize
  let result ← call (textBytes own)
  return (result, valueAt own)

@[export lean_io_create_tempfile]
unsafe def createTemporaryFile : IO (IO.FS.Handle × String) := do
  let (file, path) ← withNewName fun path => do
    let file ← C.mkstemp path
    finished file
    return file
  discard <| C.fcntl file.toUInt64 setFileFlags closesOnExec
  return (← handleOf file, path)

@[export lean_io_create_tempdir]
def createTemporaryFolder : IO String := do
  let ((), path) ← withNewName fun path => do if (← C.mkdtemp path) == 0 then throwLastError
  return path

/-! ## The time of day -/

@[export lean_get_current_time]
def currentTime : IO (Int × Int) := do
  let now ← nanoseconds .real
  return ((now / nanosecondsOfSecond).toNat, (now % nanosecondsOfSecond).toNat)

end Runtime
