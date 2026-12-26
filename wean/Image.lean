import Lean.CompactedRegion
import wean.Runtime.Compact

/-!
Makes the image of a library (`Runtime/Image.lean`): `image <folder of the library> <image>`. It is made twice, first to see
how large it is, then where it ends with the memory, so that the heap has all that is below.
-/

open Runtime Lean

/-- The endings of a module's files. Those of a group may point into the ones before them, and into no others. -/
def groups : List (List String) := [[".olean", ".olean.server", ".olean.private"], [".ir.sig", ".ir"]]
def moduleEnding : String := ".olean"

/-- The modules with their paths from the folder on. -/
partial def modulesIn (folder : String) (inner : String := "") : IO (Array String) := do
  let mut found := #[]
  for entry in (← System.FilePath.readDir (folder ++ inner)).qsort (·.fileName < ·.fileName) do
    let path := inner ++ entry.fileName
    if ← entry.path.isDir then found := found ++ (← modulesIn folder (path ++ "/"))
    else if path.endsWith moduleEnding then found := found.push (path.dropEnd moduleEnding.length).toString
  return found

/-- What the memory can hold (`Wasm.mostPages`), and where the first image is made. -/
def memoryStop : Address := by_width 0xffff0000 0x3ffff0000
def firstStart : Address := by_width 0x80000000 0x200000000

/-- Puts the objects of a file at the end of the image: the region they are, and what the index has to say of them. -/
def take (image : Address) (path : String) (regions : Array NonScalar) : IO (NonScalar × ImagePart) := do
  let stopAt := image.past imageStopAt
  let start ← load stopAt
  let (_, region) ← ofExcept (← placed regions fun regions => (takeRegion path regions (.after start)).toBaseIO)
  let field (index : Address) : BaseIO Address := placed region (fieldOf · index)
  let size ← field regionSizeField
  store stopAt (start + aligned size)
  let { byteSize, modified, .. } ← System.FilePath.metadata path
  return (region, { start, size, file := ← field regionFileField, root := ← field regionRootField, bytes := byteSize, modified })

/-- Makes the image at an address; how many bytes it has. -/
unsafe def makeAt (image : Address) (folder output : String) : IO Address := do
  unless ← makeRoomForImage image memoryStop do throw (.userError "there is no memory for the image")
  store64 image imageMark
  store (image.past imageStartAt) image
  store (image.past imageStopAt) (image.past imageObjectsAt)
  store64 (image.past imageIndexAt) 0
  let mut index : ImageIndex := {}
  for name in ← modulesIn folder do
    for group in groups do
      let mut regions := #[]
      for ending in group do
        unless ← System.FilePath.pathExists (folder ++ name ++ ending) do continue
        let (region, part) ← take image (folder ++ name ++ ending) regions
        regions := regions.push region
        index := index.insert (name ++ ending) part
  let beside := output ++ ".index"
  discard <| CompactedRegion.save beside `index index #[] none
  let (_, { start, root, .. }) ← take image beside #[]
  IO.FS.removeFile beside
  store (image.past imageIndexAt) (start + root)
  return (← load (image.past imageStopAt)) - image

unsafe def make (folder output : String) : IO Unit := do
  let size ← makeAt firstStart folder output
  let image := (memoryStop - size) &&& ~~~0xffff
  writeFile output image (← makeAt image folder output) .empty

unsafe def main : List String → IO UInt32
  | [folder, output] => do
    make (if folder.endsWith "/" then folder else folder ++ "/") output
    return 0
  | _ => do
    IO.eprintln "image <folder of the library> <image>"
    return 2
