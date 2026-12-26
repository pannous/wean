import wean.Runtime.LongForm
import Std.Data.HashMap

/-!
The image of a library: all its module files in one, already made into this machine's objects (`wean/Image.lean` makes it).
It lies at the address that it was made for, so it is mapped as it is, and of a proof that nobody looks at no byte is read.
An index in it says for each file where its objects are. A file that is another than the image was made of is read itself.
-/

namespace Runtime
open Backend.Layout

/-- `wean's image of a library`, in eight letters, or `wide image`: a program of one width takes none of the other. -/
@[inline] def imageMark : UInt64 := by_width 0x6567616d696e6577 0x67616d6965646977
/-- After the mark: where the image begins and ends, and its index. The objects follow. -/
@[inline] def imageStartAt : Nat := 8
@[inline] def imageStopAt : Nat := 8 + wordBytes
@[inline] def imageIndexAt : Nat := 8 + 2 * wordBytes
@[inline] def imageObjectsAt : Nat := byWidth 24 32

/-- Beside the folder of the program and that of the library, whose files the index names from there on. -/
def imageName : String := "library.image"
def libraryFolder : String := "lib/lean/"

/-- What the image has of a file: the fields of its region, and by what to see that the file is still the same. -/
structure ImagePart where
  start : Address
  size : Address
  file : Address
  root : Address
  bytes : UInt64
  modified : IO.FS.SystemTime
  deriving Inhabited

abbrev ImageIndex := Std.HashMap String ImagePart

/-- An image that is in use, and the folder of its library. -/
structure Image where
  folder : String
  index : ImageIndex

/-- Keeps the heap below `start` and makes the memory reach up to `stop`; whether that was possible. -/
def makeRoomForImage (start stop : Address) : BaseIO Bool := do
  if (← extend 0) > start then return false
  let (needed, pages) := ((stop - 1) >>> pageShift.toAddress + 1, ← memoryPages)
  if needed > pages && (← growMemory (needed - pages)) == refused then return false
  store ceilingAt.toAddress start
  return true

/-- To read and write; for this program alone; at this very address. -/
def mapsToUse : Wide := 1 ||| 2
def mapsAlone : Wide := 2
def mapsHere : Wide := 0x10

def openImage : IO (Option Image) := do
  let program ← programPath
  let folder := "/".intercalate ((program.splitOn "/").dropLast.dropLast) ++ "/"
  let path := folder ++ imageName
  let .ok file ← (openFile path .read).toBaseIO | return none
  let room ← allocate (imageObjectsAt.toAddress.past fieldsAt) 0 0
  let header := room.past fieldsAt
  try
    let count ← readSome file header imageObjectsAt.toAddress
    let (start, stop, index) := (← load (header.past imageStartAt), ← load (header.past imageStopAt), ← load (header.past imageIndexAt))
    let size := (← seek file 0 .stop)
    if count != imageObjectsAt.toAddress || (← load64 header) != imageMark || stop < start || size != (stop - start).toUInt64 then
      throw (.userError s!"'{path}' is no whole image of a library")
    unless ← makeRoomForImage start stop do return none
    discard <| given (← C.mmap start size mapsToUse (mapsAlone ||| mapsHere) file.toUInt64 0) path
    return some { folder := folder ++ libraryFolder, index := valueAt index }
  finally
    release room
    discard <| C.close file.toUInt64

/-- The image, once a file was asked for: `none` if there is none. -/
initialize imageInUse : IO.Ref (Option (Option Image)) ← IO.mkRef none

def image : IO (Option Image) := do
  if let some known ← imageInUse.get then return known
  let found ← openImage
  imageInUse.set (some found)
  return found

/-- What the image has of the file as it is now. -/
def inImage? (path : String) : IO (Option ImagePart) := do
  let some { folder, index } ← image | return none
  unless path.startsWith folder do return none
  let some part := index[(path.drop folder.length).toString]? | return none
  let state ← stateOf path C.stat
  return if state.byteSize == part.bytes && state.modified == part.modified then some part else none

/-- Whether a region lies in the image, which stays for the whole run. -/
def isInImage (start : Address) : BaseIO Bool := do
  let ceiling ← load ceilingAt.toAddress
  return ceiling != 0 && start >= ceiling

end Runtime
