import Runtime.World

/-!
Files and folders. The host gives a program some opened folders, each under a name; a path is looked up in the one whose
name it begins with. A path that does not start at the root belongs to the folder the program is in.
-/

namespace Runtime
open Backend.Layout

@[extern wasm "wasi_snapshot_preview1.fd_prestat_get"]
opaque hostFolder (file to : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.fd_prestat_dir_name"]
opaque hostFolderName (file to size : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_open"]
opaque hostOpen (folder follow path size how : Address) (rights inherited : UInt64) (flags to : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_filestat_get"]
opaque hostPathState (folder follow path size to : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_create_directory"]
opaque hostCreateFolder (folder path size : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_remove_directory"]
opaque hostRemoveFolder (folder path size : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_unlink_file"]
opaque hostRemoveFile (folder path size : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_rename"]
opaque hostRename (folder path size folder' path' size' : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_link"]
opaque hostLink (folder follow path size folder' path' size' : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.path_readlink"]
opaque hostReadLink (folder path size to room used : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.fd_readdir"]
opaque hostReadFolder (file to room : Address) (start : UInt64) (used : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.fd_filestat_set_size"]
opaque hostSetSize (file : Address) (size : UInt64) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.environ_sizes_get"]
opaque hostVariableSizes (count bytes : Address) : BaseIO Address
@[extern wasm "wasi_snapshot_preview1.environ_get"]
opaque hostVariables (places bytes : Address) : BaseIO Address

/-! ## The environment -/

partial def variableAt (places index count : Address) (start : String) : BaseIO (Option String) := do
  if index == count then return none
  let place ← load (places + word index)
  let entry : String := valueAt (← textAt place place)
  if entry.startsWith start then return some (entry.drop start.length).toString
  variableAt places (index + 1) count start

@[export lean_io_getenv]
def variable? (name : Address) : BaseIO (Option String) := do
  keep name
  discard <| hostVariableSizes rowAt (rowAt + 4)
  let count ← load rowAt
  let room ← allocate (fieldsAt.toUSize + word count + (← load (rowAt + 4))) 0 0
  let places := room.past fieldsAt
  discard <| hostVariables places (places + word count)
  let found ← variableAt places 0 count ((valueAt name : String) ++ "=")
  release room
  return found

/-! ## Paths -/

/-- The folder the program is in, once it has changed it. -/
def folderNow : BaseIO (Option String) := do
  let known ← load folderNowAt
  if known != 0 then
    keep known
    return some (valueAt known)
  return none

/-- The folder the program is in: what it has set, else what the host's environment says. -/
def currentFolder : IO String := do
  if let some folder ← folderNow then return folder
  match ← placed "PWD" variable? with
  | some folder => return folder
  | none => throw (.userError "failed to retrieve current working directory")

def isAbsolute (path : String) : Bool := path.startsWith "/"

def joined (folder path : String) : String := if folder.endsWith "/" then folder ++ path else s!"{folder}/{path}"

/-- What is left of a path inside a folder of this name. -/
def inside (name path : String) : Option String :=
  let rest (text : String) := let text := (text.dropWhile '/').toString; if text.isEmpty then "." else text
  if name == "." || name.isEmpty then if isAbsolute path then none else some path
  else if name == "/" then if isAbsolute path then some (rest path) else none
  else if path == name || path.startsWith (joined name "") then some (rest (path.drop name.length).toString)
  else none

/-- The first number of a file that the host's folders have. -/
def firstFolder : Address := 3

/-- The host's folder whose name is the longest start of a path, and the rest of the path. -/
partial def folderOf (path : String) (file : Address) (best : Option (Nat × Address × String)) :
    BaseIO (Option (Nat × Address × String)) := do
  if (← hostFolder file rowAt) != 0 then return best
  let size ← load (rowAt + 4)
  let text ← newText size 0 size
  discard <| hostFolderName file (textBytes text) size
  store (text.past textLengthAt) (← countChars (textBytes text) (textBytes text + size) 0)
  let name : String := valueAt text
  let better := match inside name path, best with
    | some rest, some (length, _) => if name.length > length then some (name.length, file, rest) else best
    | some rest, none => some (name.length, file, rest)
    | none, _ => best
  folderOf path (file + 1) better

/-- A path as the host takes it: one of its folders and the path inside that. -/
structure Located where
  folder : Address
  rest : String
  deriving Nonempty

/-- Whether a path goes up from where it starts or from a folder in it. -/
def leadsUp (path : String) : Bool := !isAbsolute path && (path.splitOn "/").contains ".."

partial def locate (path : String) : IO Located := do
  if path.contains '\x00' then throw (.invalidArgument path 22 "string contains NUL bytes")
  let full ← match ← folderNow with
    | some folder => pure (if isAbsolute path then path else joined folder path)
    -- the host lets no path lead out of the folder where it starts
    | none => if leadsUp path then return ← locate (joined (← currentFolder) path) else pure path
  match ← folderOf full firstFolder none with
  | some (_, folder, rest) => return { folder, rest }
  | none => throw (.permissionDenied path 1 "the host has opened no folder that holds this path")

/-- Gives a call of the host the folder and the place and size of the path inside it. -/
@[inline] def Located.give (located : Located) (call : Address → Address → Address → BaseIO Address) : BaseIO Address :=
  placed located.rest fun rest => do call located.folder (textBytes rest) (← textSize rest)

@[inline] def onPath (path : String) (call : Address → Address → Address → BaseIO Address) : IO Unit := do
  finished (← (← locate path).give call) path

/-! ## Opening -/

/-- How a file is opened, by the host's bits. -/
structure Opening where
  /-- Whether a link at the end of the path is followed. -/
  follow : Bool := true
  reads : Bool := false
  writes : Bool := false
  creates : Bool := false
  folder : Bool := false
  exclusive : Bool := false
  empties : Bool := false
  appends : Bool := false
  deriving Inhabited

@[inline] def bit (set : Bool) (value : Address) : Address := if set then value else 0

def Opening.how (opening : Opening) : Address :=
  bit opening.creates 1 ||| bit opening.folder 2 ||| bit opening.exclusive 4 ||| bit opening.empties 8

/-- To read, seek, tell, see the state, and list a folder; to write, sync, and change the size. -/
def Opening.rights (opening : Opening) : UInt64 :=
  (if opening.reads then 0x20402e else 0x20002c) ||| (if opening.writes then 0x400151 else 0)

def openFile (path : String) (opening : Opening) : IO Address := do
  onPath path fun folder place size =>
    hostOpen folder (bit opening.follow 1) place size opening.how opening.rights opening.rights (bit opening.appends 1) rowAt
  load rowAt

/-- By `IO.FS.Mode`. -/
def openings : Array Opening := #[
  { reads := true },
  { writes := true, creates := true, empties := true },
  { writes := true, creates := true, empties := true, exclusive := true },
  { reads := true, writes := true },
  { writes := true, creates := true, appends := true }]

@[export lean_io_prim_handle_mk]
unsafe def openHandle (path : Address) (mode : UInt8) : IO IO.FS.Handle := do
  keep path
  handleOf (← openFile (valueAt path) openings[mode.toNat]!)

@[export lean_io_prim_handle_rewind]
def rewind (handle : Address) : IO Unit := do finished (← hostSeek (← fileOf handle) 0 0 rowAt)

/-- Cuts a file where it is read or written next. -/
@[export lean_io_prim_handle_truncate]
def truncate (handle : Address) : IO Unit := do
  let file ← fileOf handle
  finished (← hostSeek file 0 1 rowAt)
  finished (← hostSetSize file (← load64 rowAt))

def unsupported (what : String) : IO α := throw (.unsupportedOperation 95 s!"WASI has no {what}")

@[export lean_io_prim_handle_lock] def lockFile (_ : Address) (_ : Bool) : IO Unit := unsupported "locks of files"
@[export lean_io_prim_handle_try_lock] def tryLockFile (_ : Address) (_ : Bool) : IO Bool := unsupported "locks of files"
@[export lean_io_prim_handle_unlock] def unlockFile (_ : Address) : IO Unit := unsupported "locks of files"
@[export lean_chmod] def setRights (_ : Address) (_ : UInt32) : IO Unit := unsupported "rights of files"

/-! ## Files and folders by their path -/

/-- A text that stays the caller's. -/
def borrowed (text : Address) : BaseIO String := do
  keep text
  return valueAt text

@[export lean_io_create_dir]
def createFolder (path : Address) : IO Unit := do onPath (← borrowed path) hostCreateFolder
@[export lean_io_remove_dir]
def removeFolder (path : Address) : IO Unit := do onPath (← borrowed path) hostRemoveFolder
@[export lean_io_remove_file]
def removeFile (path : Address) : IO Unit := do onPath (← borrowed path) hostRemoveFile

@[export lean_io_rename]
def rename (path target : Address) : IO Unit := do
  let (path, target) := (← borrowed path, ← borrowed target)
  let (from_, to) := (← locate path, ← locate target)
  let code ← from_.give fun folder place size => to.give fun folder' place' size' =>
    hostRename folder place size folder' place' size'
  finished code s!"{path} and/or {target}"

@[export lean_io_hard_link]
def link (path target : Address) : IO Unit := do
  let (path, target) := (← borrowed path, ← borrowed target)
  let (from_, to) := (← locate path, ← locate target)
  let code ← from_.give fun folder place size => to.give fun folder' place' size' =>
    hostLink folder 0 place size folder' place' size'
  finished code path

/-- Where the parts of the host's state of a file lie, and its size. -/
@[inline] def stateKindAt : Nat := 16
@[inline] def stateLinksAt : Nat := 24
@[inline] def stateSizeAt : Nat := 32
@[inline] def stateAccessedAt : Nat := 40
@[inline] def stateModifiedAt : Nat := 48
@[inline] def stateBytes : Nat := 64

def timeOf (nanoseconds : UInt64) : IO.FS.SystemTime :=
  let second := 1000000000
  { sec := (nanoseconds / second).toNat, nsec := (nanoseconds % second).toUInt32 }

/-- By the host's kinds of files. -/
def fileType (kind : Address) : IO.FS.FileType :=
  if kind == 3 then .dir else if kind == 4 then .file else if kind == 7 then .symlink else .other

def stateOf (path : String) (follow : Bool) : IO IO.FS.Metadata := do
  let state ← allocate (fieldsAt.toUSize + stateBytes.toUSize) 0 0
  let at_ := state.past fieldsAt
  let result ← (onPath path fun folder place size => hostPathState folder (bit follow 1) place size at_).toBaseIO
  let found : IO.FS.Metadata := {
    accessed := timeOf (← load64 (at_.past stateAccessedAt)), modified := timeOf (← load64 (at_.past stateModifiedAt))
    byteSize := ← load64 (at_.past stateSizeAt), numLinks := ← load64 (at_.past stateLinksAt)
    type := fileType (← load8 (at_.past stateKindAt)) }
  release state
  match result with
  | .ok _ => return found
  | .error error => throw error

@[export lean_io_metadata]
def metadata (path : Address) : IO IO.FS.Metadata := do stateOf (← borrowed path) true
@[export lean_io_symlink_metadata]
def linkMetadata (path : Address) : IO IO.FS.Metadata := do stateOf (← borrowed path) false

/-! ### What a folder holds -/

/-- An entry of the host's list: the mark of the next one, the length of its name, and the name. -/
@[inline] def entryNameSizeAt : Nat := 16
@[inline] def entryNameAt : Nat := 24

/-- The whole entries of a filled piece, and the mark from which to read on. -/
partial def entriesIn (path : String) (place stop : Address) (next : UInt64) (found : Array IO.FS.DirEntry) :
    BaseIO (UInt64 × Array IO.FS.DirEntry) := do
  if place.past entryNameAt > stop then return (next, found)
  let size ← load (place.past entryNameSizeAt)
  let after := place.past entryNameAt + size
  if after > stop then return (next, found)
  let name : String := valueAt (← textOf (place.past entryNameAt) size)
  let next ← load64 place
  entriesIn path after stop next (if name == "." || name == ".." then found else found.push ⟨path, name⟩)

def folderRoom : Address := 0x10000

partial def readFolderFrom (path : String) (file piece : Address) (start : UInt64) (found : Array IO.FS.DirEntry) :
    IO (Array IO.FS.DirEntry) := do
  finished (← hostReadFolder file piece folderRoom start rowAt) path
  let used ← load rowAt
  let (next, found) ← entriesIn path piece (piece + used) start found
  if used < folderRoom then return found
  readFolderFrom path file piece next found

@[export lean_io_read_dir]
unsafe def readFolder (path : Address) : IO (Array IO.FS.DirEntry) := do
  let path ← borrowed path
  let file ← openFile path { reads := true, folder := true }
  let piece ← allocate (fieldsAt.toUSize + folderRoom) 0 0
  let result ← (readFolderFrom path file (piece.past fieldsAt) 0 #[]).toBaseIO
  release piece
  discard <| hostClose file
  match result with
  | .ok found => return found
  | .error error => throw error

/-! ### Links and the real path -/

def mostLinks : Nat := 40
def linkRoom : Address := 4096

/-- Where a link leads, or none for what is no link. -/
def linkTarget (path : String) : BaseIO (Option String) := do
  let text ← newText linkRoom 0 linkRoom
  match ← (onPath path fun folder place size => hostReadLink folder place size (textBytes text) linkRoom rowAt).toBaseIO with
  | .ok _ =>
    let target ← textOf (textBytes text) (← load rowAt)
    drop text
    return some (valueAt target)
  | .error _ =>
    drop text
    return none

/-- Follows the parts of a path one after another; `done` is free of links. -/
partial def followParts (whole done : String) (parts : List String) (links : Nat) : IO String := do
  match parts with
  | [] => return if done.isEmpty then "/" else done
  | "" :: rest | "." :: rest => followParts whole done rest links
  | ".." :: rest =>
    followParts whole ("/".intercalate ((done.splitOn "/").dropLast)) rest links
  | part :: rest =>
    let next := s!"{done}/{part}"
    match ← linkTarget next with
    | none => followParts whole next rest links
    | some target =>
      if links == 0 then throw (.invalidArgument whole 40 "too many symbolic links encountered")
      followParts whole (if isAbsolute target then "" else done) (target.splitOn "/" ++ rest) (links - 1)

@[export lean_io_current_dir] def currentDir : IO String := currentFolder
@[export lean_io_process_get_current_dir] def processDir : IO String := currentFolder

@[export lean_io_realpath]
def realPath (path : String) : IO String := do
  discard <| stateOf path true
  let whole ← if isAbsolute path then pure path else do pure (joined (← currentFolder) path)
  followParts path "" (whole.splitOn "/") mostLinks

@[export lean_io_process_set_current_dir]
def setCurrentDir (path : Address) : IO Unit := do
  let path ← borrowed path
  let state ← stateOf path true
  unless state.type == .dir do throw (.inappropriateType path 20 "not a directory")
  let whole ← if isAbsolute path then pure path else do pure (joined (← currentFolder) path)
  let known ← load folderNowAt
  store folderNowAt (addressOf whole)
  if known != 0 then drop known

@[export lean_io_app_path]
def programPath : IO String := do
  discard <| hostArgumentSizes rowAt (rowAt + 4)
  let count ← load rowAt
  if count == 0 then throw (.userError "failed to locate application")
  let room ← allocate (fieldsAt.toUSize + word count + (← load (rowAt + 4))) 0 0
  let places := room.past fieldsAt
  discard <| hostArguments places (places + word count)
  let place ← load places
  let path : String := valueAt (← textAt place place)
  release room
  realPath path

/-! ### Files for a while -/

/-- The host's error for what is there already. -/
def existsNumber : UInt32 := 17
def mostTries : Nat := 100

/-- Makes something under a new name in the folder for such files. -/
@[specialize] partial def withNewName (make : String → IO α) (tries : Nat := mostTries) : IO α := do
  let folder := (← placed "TMPDIR" variable?).getD "/tmp"
  let letters := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".toList.toArray
  let chance ← randomBytes 8
  let ending := String.ofList (chance.toList.map fun byte => letters[byte.toNat % letters.size]!)
  try make (joined folder s!"tmp.{ending}")
  catch
    | .alreadyExists file number details =>
      if tries == 0 then throw (.alreadyExists file number details) else withNewName make (tries - 1)
    | error => throw error

@[export lean_io_create_tempfile]
unsafe def createTemporaryFile : IO (IO.FS.Handle × String) :=
  withNewName fun path => do
    let file ← openFile path { reads := true, writes := true, creates := true, exclusive := true }
    return (← handleOf file, path)

@[export lean_io_create_tempdir]
def createTemporaryFolder : IO String :=
  withNewName fun path => do
    onPath path hostCreateFolder
    return path

/-! ## The time of day -/

@[export lean_get_current_time]
def currentTime : IO (Int × Int) := do
  let now ← nanoseconds .real
  let second := 1000000000
  return ((now / second).toNat, (now % second).toNat)

end Runtime
