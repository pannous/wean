import wean.Runtime.LongForm
import Std.Data.HashMap

/-!
Images: module files in one, already made into this machine's objects (`wean/ImageMaker.lean` makes them). An image lies at the
address that it was made for, so it is mapped as it is, and of a proof that nobody looks at no byte is read. One has Lean's library;
a package may have another, beside the folder of its modules (notes/package-image.md).
An index in it says for each file where its objects are. A file that is another than the image was made of is read itself.
-/

namespace Runtime
open Backend.Layout

/-- `wean's images`, in eight letters, or `wide images`: a program of one width takes none of the other. Another form of the
image or of its objects is another mark. -/
@[inline] def imageMark : UInt64 := by_width 0x7365676d696e6577 0x7365676d69646977
/-- After the mark: where the image begins and ends, and its index. The objects follow. -/
@[inline] def imageStartAt : Nat := 8
@[inline] def imageStopAt : Nat := 8 + wordBytes
@[inline] def imageIndexAt : Nat := 8 + 2 * wordBytes
@[inline] def imageObjectsAt : Nat := byWidth 24 32

/-- Beside the folder of the program and that of the library. -/
def libraryImageName : String := "library.image"
/-- Behind the path of a folder of modules. -/
def packageImageEnding : String := s!".{width}.image"

/-- What the image has of a file: the fields of its region, and by what to see that the file is still the same. -/
structure ImagePart where
  start : Address
  size : Address
  file : Address
  root : Address
  bytes : UInt64
  modified : IO.FS.SystemTime
  deriving Inhabited

/-- The files of a folder, by their paths from there on. -/
structure ImageFolder where
  /-- In the image from its own folder on; whole where the image is in use. It ends with a slash. -/
  path : String
  parts : Std.HashMap String ImagePart

structure ImageIndex where
  folders : Array ImageFolder
  /-- What makes the image anew, in words. -/
  anew : String
  deriving Inhabited

/-- An image that is in use. -/
structure Image where
  path : String
  start : Address
  stop : Address
  index : ImageIndex

/-! ## Paths -/

/-- A path without steps that lead nowhere, from the root on. A link stays what it is. -/
def wholePath (path : String) : IO String := do
  let path ← if path.startsWith "/" then pure path else return s!"{← currentFolder}/{path}"
  let names := (path.splitOn "/").foldl (init := []) fun names name =>
    match name with
    | "" | "." => names
    | ".." => names.drop 1
    | _ => name :: names
  return "/" ++ "/".intercalate names.reverse

/-- The folder of a whole path, with its slash. -/
def folderOf (path : String) : String := "/".intercalate (path.splitOn "/").dropLast ++ "/"

/-! ## Mapping -/

/-- Keeps the heap below `start` and makes the memory reach up to `stop`; whether that was possible. -/
def makeRoomForImage (start stop : Address) : BaseIO Bool := do
  if (← extend 0) > start then return false
  let (needed, pages) := ((stop - 1) >>> pageShift.toAddress + 1, ← memoryPages)
  if needed > pages && (← growMemory (needed - pages)) == refused then return false
  let ceiling ← load ceilingAt.toAddress
  if ceiling == 0 || start < ceiling then store ceilingAt.toAddress start
  return true

/-- To read and write; for this program alone; at this very address. -/
def mapsToUse : Wide := 1 ||| 2
def mapsAlone : Wide := 2
def mapsHere : Wide := 0x10

/-- Maps `size` bytes of a file from `offset` on, both multiples of what the system maps at once. -/
def mapHere (file : UInt32) (path : String) (offset : Wide) (start size : Address) : IO Unit := do
  discard <| given (← C.mmap start size.toUInt64 mapsToUse (mapsAlone ||| mapsHere) file.toUInt64 offset) path

/-- The image of an open file, whose place none of `others` may have. -/
def mapImage (file : UInt32) (path : String) (others : Array Image) : IO Image := do
  let refuse (why : String) : IO Unit := throw (.userError why)
  let room ← allocate (imageObjectsAt.toAddress.past fieldsAt) 0 0
  let header := room.past fieldsAt
  try
    let count ← readSome file header imageObjectsAt.toAddress
    let (start, stop, index) := (← load (header.past imageStartAt), ← load (header.past imageStopAt), ← load (header.past imageIndexAt))
    let size := (← seek file 0 .stop)
    if count != imageObjectsAt.toAddress || (← load64 header) != imageMark then refuse "it is no image that this wean can use"
    if stop < start || size != (stop - start).toUInt64 then refuse "it is not whole"
    if let some other := others.find? fun other => start < other.stop && other.start < stop then
      refuse s!"'{other.path}' has its place in the memory"
    unless ← makeRoomForImage start stop do refuse "the program has its place in the memory"
    mapHere file path 0 start (stop - start)
    let { folders, anew } : ImageIndex := valueAt index
    let folders ← folders.mapM fun folder => return { folder with path := (← wholePath (folderOf path ++ folder.path)) ++ "/" }
    return { path, start, stop, index := { folders, anew } }
  finally release room

/-- The image at a path, if there is one. That one is not used is no fault of the program, but it is told. -/
def openImage? (path : String) (others : Array Image) : IO (Option Image) := do
  let .ok file ← (openFile path .read).toBaseIO | return none
  try return some (← mapImage file path others)
  catch error =>
    complain s!"wean: '{path}' is not used: {error}"
    return none
  finally discard <| C.close file.toUInt64

/-! ## What is in use -/

/-- The image of the library, once a file was asked for, and those of packages, once one was that is not the library's. -/
initialize libraryImages : IO.Ref (Option (Array Image)) ← IO.mkRef none
initialize packageImages : IO.Ref (Option (Array Image)) ← IO.mkRef none
/-- The images of which a file was told that is another now. -/
initialize imagesTold : IO.Ref (Array String) ← IO.mkRef #[]

def usedOr (images : IO.Ref (Option (Array Image))) (open_ : IO (Array Image)) : IO (Array Image) := do
  if let some known ← images.get then return known
  let found ← open_
  images.set (some found)
  return found

def imageOfLibrary : IO (Array Image) := usedOr libraryImages do
  let path := folderOf (folderOf (← programPath)|>.dropEnd 1 |>.toString) ++ libraryImageName
  return (← openImage? path #[]).toArray

/-- Where Lean looks for modules (lean/src/Lean/Util/Path.lean). -/
def searchedFolders : IO (List String) := do
  let some path ← placed "LEAN_PATH" variable? | return []
  ((path.splitOn ":").filter (· != "")).mapM (wholePath ·)

/-- Those beside the folders where modules are looked for, but for the one at `leftOut`. -/
def imagesOfPackages (leftOut : Option String := none) : IO (Array Image) := usedOr packageImages do
  let library ← imageOfLibrary
  let mut found := #[]
  for folder in ← searchedFolders do
    let path := folder ++ packageImageEnding
    if some path == leftOut then continue
    found := found ++ (← openImage? path (library ++ found)).toArray
  return found

/-- Tells once of an image that a file is no longer the one that it was made of. -/
def Image.tellOfOther (image : Image) (path : String) : IO Unit := do
  if (← imagesTold.get).contains image.path then return
  imagesTold.modify (·.push image.path)
  complain s!"wean: '{path}' is no longer the file that '{image.path}' was made of; such files are read themselves, which takes longer. The image is made anew by {image.index.anew}"

def Image.part? (image : Image) (path : String) : Option ImagePart :=
  image.index.folders.findSome? fun folder =>
    if path.startsWith folder.path then folder.parts[(path.drop folder.path.length).toString]? else none

/-- What an image has of the file as it is now. -/
def inImage? (path : String) : IO (Option ImagePart) := do
  let find (images : Array Image) (path : String) := images.findSome? fun image => (image.part? path).map (image, ·)
  let library ← imageOfLibrary
  let found? ← match find library path with
    | some found => pure (some found)
    | none => do
      let images := library ++ (← imagesOfPackages)
      if images.isEmpty then return none
      match find images path with
      | some found => pure (some found)
      | none => pure (find images (← wholePath path))
  let some (image, part) := found? | return none
  let state ← stateOf path C.stat
  if state.byteSize == part.bytes && state.modified == part.modified then return some part
  image.tellOfOther path
  return none

/-- Whether a region lies in an image, which stays for the whole run. -/
def isInImage (start : Address) : BaseIO Bool := do
  let ceiling ← load ceilingAt.toAddress
  return ceiling != 0 && start >= ceiling

end Runtime
