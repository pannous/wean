import Lean.CompactedRegion
import Lean.Util.Path
import wean.Backend.Head
import wean.Runtime.Compact

/-!
Makes images (`Runtime/Image.lean`, notes/package-image.md): of what a module imports with that module, or of all modules of a folder.
First the size of each file's objects is found, so that all places are known. Then the objects are made at their places and written,
and what is written is mapped from there, so that an image takes no more memory of its own than one piece.
-/

namespace ImageMaker
open Runtime Lean

/-- The endings of a module's files. Those of a group may point into the ones before them, and into no others. -/
def groups : List (List String) := [[".olean", ".olean.server", ".olean.private"], [".ir.sig", ".ir"]]
def moduleEnding : String := ".olean"

/-- What the memory can hold (`Wasm.mostPages`). -/
def memoryStop : Address := by_width 0xffff0000 0x3ffff0000
/-- What images leave of it for the programs themselves. -/
def keptForPrograms : Address := memoryStop / 3
/-- Images begin and end where the system can map them. -/
def unit : Address := 0x10000
/-- So many bytes are written at once. -/
def piece : Address := 0x4000000

def megabytes (bytes : UInt64) : String := s!"{bytes >>> 20} MB"

/-- A module that is to be in the image: the folder where modules are looked for, and its path from there on, without an ending. -/
structure Module where
  folder : String
  name : String

def counted (modules : Array Module) : String := if modules.size == 1 then "1 module" else s!"{modules.size} modules"

/-- A file to be laid, the size of its objects and where they begin, counted from the image. -/
structure Laid where
  folder : String
  name : String
  size : Address
  offset : Address
  bytes : UInt64
  modified : IO.FS.SystemTime
def Laid.path (file : Laid) : String := file.folder ++ file.name

/-! ## What is in it -/

/-- The modules of a folder. -/
partial def modulesIn (folder : String) (inner : String := "") : IO (Array Module) := do
  let mut found := #[]
  for entry in (← System.FilePath.readDir (folder ++ inner)).qsort (·.fileName < ·.fileName) do
    let path := inner ++ entry.fileName
    if ← entry.path.isDir then found := found ++ (← modulesIn folder (path ++ "/"))
    else if path.endsWith moduleEnding then found := found.push { folder, name := (path.dropEnd moduleEnding.length).toString }
  return found

def moduleOf (name : Name) : IO Module := do
  let file ← wholePath (← findOLean name).toString
  let inner := "/".intercalate (name.components.map (·.toString (escape := false)))
  return { folder := (file.dropEnd (inner.length + moduleEnding.length)).toString, name := inner }

structure Walk where
  known : NameSet := {}
  modules : Array Module := #[]

/-- The module after all that it imports, but for what an image has already. -/
partial def withImports (walk : Walk) (name : Name) : IO Walk := do
  if walk.known.contains name then return walk
  let walk := { walk with known := walk.known.insert name }
  let module ← moduleOf name
  let file := module.folder ++ module.name ++ moduleEnding
  if (← inImage? file).isSome then return walk
  let walk ← (← Backend.headOf file).imports.foldlM (fun walk (name, _) => withImports walk name) walk
  return { walk with modules := walk.modules.push module }

/-! ## Making it -/

def sizeOf (region : NonScalar) : BaseIO Address := placed region (fieldOf · regionSizeField)

/-- The sizes of the objects of files that may point into the ones before them. -/
def sizesOf (paths : List String) : IO (List Address) := by_width
  (do
    let mut regions := #[]
    for path in paths do
      let (_, region) ← ofExcept (← placed regions fun regions => (takeRegion path regions).toBaseIO)
      regions := regions.push region
    let sizes ← regions.toList.mapM (sizeOf ·)
    for region in regions.reverse do freeRegion (addressOf region)
    return sizes)
  -- objects as they lie in the file
  (paths.mapM fun (path : String) => return (← System.FilePath.metadata path).byteSize)

/-- Gives each file its place, one after another; and where the last one ends, which may be more than the memory has. -/
def lay (modules : Array Module) : IO (Array (List Laid) × UInt64) := do
  let mut (laid, stop) := (#[], imageObjectsAt.toUInt64)
  for { folder, name } in modules do
    for group in groups do
      let endings ← group.filterM fun ending => System.FilePath.pathExists (folder ++ name ++ ending : String)
      let sizes ← sizesOf (endings.map (folder ++ name ++ ·))
      let mut files := []
      for (ending, size) in endings.zip sizes do
        let { byteSize, modified, .. } ← System.FilePath.metadata (folder ++ name ++ ending : String)
        files := { folder, name := name ++ ending, size, offset := stop.toAddress, bytes := byteSize, modified } :: files
        stop := stop + (aligned size).toUInt64
      laid := laid.push files.reverse
  return (laid, stop)

/-- From a folder to another, both whole paths. -/
def stepsFrom (start target : String) : String :=
  let rec go : List String → List String → List String
    | one :: start, other :: target => if one == other then go start target else (one :: start).map (fun _ => "..") ++ other :: target
    | start, target => start.map (fun _ => "..") ++ target
  let names (path : String) := (path.splitOn "/").filter (· != "")
  "/".intercalate (go (names start) (names target)) ++ "/"

/-- Adds a file to the index, whose folders are told from that of the image on. -/
def withPart (index : ImageIndex) (place : String) (file : Laid) (part : ImagePart) : ImageIndex :=
  let path := stepsFrom place file.folder
  let added (folder : ImageFolder) := { folder with parts := folder.parts.insert file.name part }
  { index with folders := match index.folders.findIdx? (·.path == path) with
    | some at_ => index.folders.modify at_ added
    | none => index.folders.push (added { path, parts := {} }) }

/-- Writes the index as a file of its own, for as long as it is used. -/
unsafe def withFileOf (index : ImageIndex) (output : String) (use : String → IO α) : IO α := do
  let beside := output ++ ".index"
  discard <| CompactedRegion.save beside `index index #[] none
  try use beside finally IO.FS.removeFile beside

/-- The file that is written, the image's place, and up to where it is written. -/
structure Writing where
  file : UInt32
  path : String
  start : Address
  done : Address

/-- Writes what is made up to `stop`, and has it from the file from now on. -/
def Writing.upTo (writing : Writing) (stop : Address) : IO Writing := do
  let size := stop - writing.done
  if size == 0 then return writing
  writeWhole writing.file writing.done size
  mapHere writing.file writing.path (writing.done - writing.start).toUInt64 writing.done size
  return { writing with done := stop }

/-- Makes the objects of a file at a place; its region and what the index has to say of it. -/
def make (file : Laid) (start : Address) (regions : Array NonScalar) : IO (NonScalar × ImagePart) := do
  let (_, region) ← ofExcept (← placed regions fun regions => (takeRegion file.path regions (.after start)).toBaseIO)
  let field (index : Address) : BaseIO Address := placed region (fieldOf · index)
  let size ← sizeOf region
  if size > file.size then throw (.userError s!"'{file.path}' has changed while the image was made")
  return (region, { start, size, file := ← field regionFileField, root := ← field regionRootField, bytes := file.bytes, modified := file.modified })

/-- Makes the image of these modules below `limit`; how many bytes it has. -/
unsafe def write (modules : Array Module) (limit : Address) (output anew : String) : IO Address := do
  let place := folderOf output
  let (laid, objectsStop) ← lay modules
  let empty : ImageIndex := { folders := #[], anew }
  -- the numbers in an index do not change its size, but two rows that are alike would be one, so each has a number of its own
  let sketch := laid.flatMap (·.toArray) |>.zipIdx |>.foldl (init := empty) fun index (file, number) =>
    withPart index place file { start := file.offset, size := file.size, file := number.toAddress, root := 0, bytes := file.bytes, modified := file.modified }
  let indexSize ← withFileOf sketch output fun path => return (← sizesOf [path]).headD 0
  let size := objectsStop + (aligned indexSize).toUInt64
  let most := if limit > keptForPrograms then limit - keptForPrograms else 0
  if size > most.toUInt64 then
    throw (.userError s!"an image of {counted modules} takes {megabytes size}. Of the {megabytes memoryStop.toUInt64} of memory, {megabytes (memoryStop - limit).toUInt64} belong to the images that are there and {megabytes keptForPrograms.toUInt64} are kept for programs, so there is room for {megabytes most.toUInt64}")
  let (size, objectsStop) := (size.toAddress, objectsStop.toAddress)
  let start := (limit - size) &&& ~~~(unit - 1)
  let stop := start + size
  unless ← makeRoomForImage start stop do throw (.userError "there is no memory for the image")
  let beside := s!"{output}.tmp.{← C.getpid}"
  IO.FS.writeFile beside ""
  let file ← openFile beside .readWrite
  try
    let mut writing : Writing := { file, path := beside, start, done := start }
    let mut index := empty
    for files in laid do
      let mut regions := #[]
      for file in files do
        let (region, part) ← make file (start + file.offset) regions
        regions := regions.push region
        index := withPart index place file part
        let made := (start + file.offset + aligned file.size) &&& ~~~(unit - 1)
        if made > writing.done + piece then writing ← writing.upTo made
    let root ← withFileOf index output fun path => do
      let (_, { start, root, .. }) ← make { folder := "", name := path, size := indexSize, offset := objectsStop, bytes := 0, modified := default } (start + objectsStop) #[]
      return start + root
    -- the header is what makes it an image, so it is written last
    store64 start imageMark
    store (start.past imageStartAt) start
    store (start.past imageStopAt) stop
    store64 (start.past imageIndexAt) 0
    store (start.past imageIndexAt) root
    discard <| writing.upTo stop
    discard <| seek file 0 .start
    writeWhole file start imageObjectsAt.toAddress
    IO.FS.rename beside output
  catch error =>
    IO.FS.removeFile beside
    throw error
  finally discard <| C.close file.toUInt64
  return size

/-- What makes the image of a package anew. -/
def switchOf (name : Name) : String := s!"--write-image={name}"

/-- The image of a module with all that it imports, beside the folder where it was found. -/
unsafe def ofModule (name : Name) : IO Unit := do
  let output := ((← moduleOf name).folder.dropEnd 1).toString ++ packageImageEnding
  let images := (← imageOfLibrary) ++ (← imagesOfPackages (leftOut := output))
  let { modules, .. } ← withImports {} name
  if modules.isEmpty then throw (.userError s!"{name} and all that it imports are in an image already")
  let limit := images.foldl (fun limit image => min limit image.start) memoryStop
  let size ← write modules limit output s!"lake env lean {switchOf name}"
  IO.eprintln s!"wean: {output}: {counted modules}, {megabytes size.toUInt64}"

/-- The image of all modules of a folder, by a program that has the whole memory for it. -/
unsafe def ofFolder (folder output anew : String) : IO Unit := do
  discard <| write (← modulesIn ((← wholePath folder) ++ "/")) memoryStop (← wholePath output) anew

end ImageMaker
