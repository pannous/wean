import wean.Runtime.Instructions
import wean.Backend.Layout

/-!
The heap: blocks, counts, constructors and closures. What allocates, frees or counts works on scalars only and is tail
recursive, for it may not allocate itself.
-/

namespace Runtime
open Backend.Layout

@[inline] def _root_.UInt32.past (base : UInt32) (offset : Nat) : UInt32 := base + offset.toUInt32
@[inline] def _root_.UInt64.past (base : UInt64) (offset : Nat) : UInt64 := base + offset.toUInt64
@[inline] def word (index : Address) : Address := index * wordBytes.toAddress

@[inline] def isSmall (x : Address) : Bool := x &&& 1 != 0
@[inline] def small (value : Address) : Address := value <<< 1 ||| 1
@[inline] def smallValue (x : Address) : Address := x >>> 1
@[inline] def nothing : Address := 1

/-- Where an object is as a number of 32 bits, for objects lie at multiples of 8: so the memory may have 32 GB, and 16 where a bit
is to be left. -/
@[inline] def shortPlace (x : Address) : UInt32 := by_width x (x >>> 3).toUInt32
@[inline] def longPlace (place : UInt32) : Address := by_width place (place.toUInt64 <<< 3)

/-! ## Blocks

A block of up to `mostSmall` bytes is freed into the list of its size in words of 8 bytes; a larger one has a power of
two as its size, and its class stands before the object. The runtime's own words lie at `runtimeAt`. -/

@[inline] def smallListsAt : Nat := runtimeAt
@[inline] def largeListsAt : Nat := smallListsAt + (mostSmall / 8 + 1) * wordBytes
/-- One for each power of two that an address counts, up to the largest memory. -/
@[inline] def largeListCount : Nat := byWidth 32 40
@[inline] def topAt : Nat := largeListsAt + largeListCount * wordBytes
/-- Free for the other parts of the runtime. -/
@[inline] def sharedAt : Nat := topAt + wordBytes
@[inline] def sharedBytes : Nat := byWidth 136 216
/-- Promises that nobody can keep. -/
@[inline] def abandonedAt : Nat := sharedAt + sharedBytes
/-- How many objects were made: Lean's measure of work, for limits that do not depend on the machine. 8 bytes. -/
@[inline] def heartbeatsAt : Nat := abandonedAt + 2 * wordBytes
/-- How many steps the kernel took: what its limit counts. 8 bytes. -/
@[inline] def kernelStepsAt : Nat := heartbeatsAt + 8
/-- Where the heap has to end, if something else lies above it; else zero. 8 bytes. -/
@[inline] def ceilingAt : Nat := kernelStepsAt + 8
@[inline] def sharedEnd : Nat := ceilingAt + 8
@[inline] def largeHeader : Nat := 8
/-- The largest object: its block is the largest power of two that an address can count, or that the memory can hold beside others. -/
@[inline] def largestObject : Nat := 1 <<< byWidth 31 33 - largeHeader
/-- What growing the memory gives when the host has no more. -/
@[inline] def refused : Address := by_width 0xffffffff 0xffffffffffffffff
@[inline] def pageShift : Nat := 16

/-- The bytes that are whole words of 8. -/
@[inline] def wholeLongs (bytes : Address) : Address := bytes &&& by_width 0xfffffff8 0xfffffffffffffff8
@[inline] def aligned (bytes : Address) : Address := wholeLongs (bytes + 7)

/-- Ends the program where no memory is left (`Low.lean`). -/
@[extern "wean_out_of_memory"] opaque outOfMemory : BaseIO Address

/-- The bytes of an object with `count` values of `width` behind its header, counted so that nothing is lost. -/
@[inline] def bytesWith (header : Nat) (count width : Address) : UInt64 :=
  header.toUInt64 + count.toUInt64 * width.toUInt64
/-- The same for an object to be made: the program ends where none can be so large. -/
@[inline] def bytesFor (header : Nat) (count width : Address) : BaseIO Address := do
  let bytes := bytesWith header count width
  if bytes > largestObject.toUInt64 then outOfMemory else return bytes.toAddress
/-- Room for `count` values and for `spare` more, if there can be so many. -/
@[inline] def withSpare (header : Nat) (count spare width : Address) : Address :=
  let both := count + spare
  if both < count || bytesWith header both width > largestObject.toUInt64 then count else both

/-- New memory after all that is in use. It ends at a multiple of 8, as each object has to begin. -/
def extend (bytes : Address) : BaseIO Address := do
  let bytes := aligned bytes
  let known ← load topAt.toAddress
  let start ← if known == 0 then heapStart else pure known
  let stop := start + bytes
  let ceiling ← load ceilingAt.toAddress
  if stop < start || ceiling != 0 && stop > ceiling then outOfMemory else
  let pages ← memoryPages
  let needed := (stop - 1) >>> pageShift.toAddress + 1
  if needed > pages then
    -- an eighth more than asked for, so that growing stays rare
    let more := needed - pages
    if (← growMemory (more + pages >>> 3)) == refused then
      if (← growMemory more) == refused then discard outOfMemory
  store topAt.toAddress stop
  return start

/-- Takes the first block of a list, or new memory. -/
@[inline] def takeFrom (list bytes : Address) : BaseIO Address := do
  let first ← load list
  if first == 0 then extend bytes else
  store list (← load first)
  return first

@[inline] def putInto (list block : Address) : BaseIO Unit := do
  store block (← load list)
  store list block

@[inline] def smallList (bytes : Address) : Address := (by_width (bytes >>> 1) bytes).past smallListsAt
@[inline] def largeList (power : Address) : Address := (word power).past largeListsAt

partial def giveBlocks (start stop : Address) : BaseIO Unit := do
  let rest := stop - start
  if rest <= mostSmall.toAddress then return
  let power := (wordBytes * 8 - 1).toAddress - leadingZeros rest
  putInto (largeList power) start
  giveBlocks (start + 1 <<< power) stop

/-- Gives memory back that `extend` took: the end of what is in use, or else in blocks. -/
def giveBack (start stop : Address) : BaseIO Unit := do
  if stop == (← extend 0) then store topAt.toAddress start else giveBlocks start stop

/-- What an object's header says of its bytes: zero for more than it can say. -/
@[inline] def headerBytes (bytes : Address) : Address := if bytes < 0x10000 then bytes else 0

/-- For the search after what makes objects: a program that sets its heartbeats to this many less than `lastBeat` ends
at the last of them, and the way there is shown. -/
@[inline] def isTraced : Bool := false
@[inline] def lastBeat : UInt64 := 0x10000000000

@[inline] def countBeat : BaseIO Unit := do
  let beats := (← load64 heartbeatsAt.toAddress) + 1
  if isTraced && beats == lastBeat then discard trap
  store64 heartbeatsAt.toAddress beats

@[inline] def takeSmall (bytes : Address) : BaseIO Address :=
  let room := aligned bytes
  takeFrom (smallList room) room

/-- Makes the memory at `x` an object with one owner. -/
@[inline] def asObject (x : Address) (header : UInt32) : BaseIO Address := do
  store32 x 1
  store32 (x.past sizeAt) header
  return x

/-- The word of an object's header that says its bytes, its kind's byte and its tag. -/
@[inline] def headerOf (said other tag : Address) : UInt32 := header said.toUInt32 other.toUInt32 tag.toUInt32

/-- The room of an object of `bytes`, whose header says how it is freed; `other` and `tag` are its kind's. -/
@[export wean_allocate]
def allocate (bytes other tag : Address) : BaseIO Address := do
  countBeat
  if bytes <= mostSmall.toAddress then asObject (← takeSmall bytes) (headerOf bytes other tag)
  else if bytes > largestObject.toAddress then outOfMemory else
    let power := (wordBytes * 8).toAddress - leadingZeros (bytes + largeHeader.toAddress - 1)
    let block ← takeFrom (largeList power) (1 <<< power)
    store block power
    asObject (block.past largeHeader) (headerOf (headerBytes bytes) other tag)

/-- For the search after a value that is used after it was freed: a freed object is never used again, and the first who
counts it ends the program. -/
@[inline] def isGuarded : Bool := false
@[inline] def freed : Nat := 0x70000000
@[inline] def guardCount (count : UInt32) : BaseIO Unit := do
  if isGuarded && count == freed.toUInt32 then discard trap

@[inline] def saidBytes (x : Address) : BaseIO Address := load16 (x.past sizeAt)
/-- Whether an object with these bytes in its header came from a list of small ones. -/
@[inline] def isFromSmallList (said : Address) : Bool := said - 1 < mostSmall.toAddress

/-- How many bytes an object can grow to where it is. -/
def roomOf (x : Address) : BaseIO Address := do
  let bytes ← saidBytes x
  if isFromSmallList bytes then return aligned bytes
  return 1 <<< (← load (x - largeHeader.toAddress)) - largeHeader.toAddress

/-- Gives an object's own memory back, whatever its fields hold; `bytes` as its header says them. -/
@[inline] def releaseSaid (x bytes : Address) : BaseIO Unit := do
  if isGuarded then store32 x freed.toUInt32 else
  if isFromSmallList bytes then putInto (smallList (aligned bytes)) x else
  let block := x - largeHeader.toAddress
  putInto (largeList (← load block)) block

def release (x : Address) : BaseIO Unit := do releaseSaid x (← saidBytes x)

/-- What was to be used again may be no object. -/
@[export lean_del_object]
def releaseValue (x : Address) : BaseIO Unit := do
  unless isSmall x do release x

@[inline] def tagOf (x : Address) : BaseIO Address := load8 (x.past tagAt)
@[inline] def otherOf (x : Address) : BaseIO Address := load8 (x.past otherAt)
@[inline] def isTag (tag : Address) (kind : Tag) : Bool := tag == kind.code.toAddress

/-! ## Fields

Where the counted fields of an object lie: from `fieldsStart` on, `fieldCount` words. -/

def fieldsStart (tag : Address) : Address :=
  if isTag tag .closure then closureValuesAt.toAddress
  else if isTag tag .array then arrayValuesAt.toAddress
  else fieldsAt.toAddress

def fieldCount (x tag : Address) : BaseIO Address := do
  if tag < Tag.closure.code.toAddress then otherOf x
  else if isTag tag .closure then load16 (x.past fixedAt)
  else if isTag tag .array then load (x.past arraySizeAt)
  else if isTag tag .scalarArray || isTag tag .string || isTag tag .bigNumber || isTag tag .handle then return 0
  -- a thunk has its value and its function, a task its value and what waits for it, a reference its value, a
  -- promise the task that gets the value
  else if isTag tag .reference || isTag tag .promise then return 1
  else return 2

/-! ## Counts -/

/-- Takes one owner from each field and puts what nobody owns any more before `waiting`, which is linked by the
counts. A thunk's field may be empty. -/
partial def dropFields (field stop waiting : Address) : BaseIO Address := do
  if field == stop then return waiting
  let x ← load field
  let next := field.past wordBytes
  if isSmall x || x == 0 then dropFields next stop waiting else
  let count ← load32 x
  guardCount count
  if count == 1 then
    store32 x (shortPlace waiting)
    dropFields next stop x
  else
    if count != lasting.toUInt32 then store32 x (count - 1)
    dropFields next stop waiting

@[extern wasm "c.close"] opaque C.close (file : UInt64) : BaseIO UInt32

/-- The files that the program did not open itself stay open. -/
@[inline] def firstOwnFile : Address := 3

def closeHandle (x : Address) : BaseIO Unit := do
  let file ← load (x.past fieldsAt)
  if file >= firstOwnFile then discard <| C.close file.toUInt64

/-- A promise that nobody can keep any more, while its task has no value: that task is to learn it when next a task runs. -/
@[inline] def isBroken (x tag : Address) : BaseIO Bool := do
  if isTag tag .promise then return (← load ((← load (x.past fieldsAt)).past fieldsAt)) == 0 else return false

/-- Ends an object that is no constructor: what waits then. -/
def freeSpecial (x tag waiting : Address) : BaseIO Address := do
  if ← isBroken x tag then
    -- linked by the count, for the header is still asked
    store32 x (shortPlace (← load abandonedAt.toAddress))
    store abandonedAt.toAddress x
    return waiting
  let start := x + fieldsStart tag
  let waiting ← dropFields start (start + word (← fieldCount x tag)) waiting
  if isTag tag .handle then closeHandle x
  release x
  return waiting

/-- Nearly all objects are constructors, of which the header says everything. -/
partial def freeAll (waiting : Address) : BaseIO Unit := do
  if waiting == 0 then return
  let next := longPlace (← load32 waiting)
  let header ← load32 (waiting.past sizeAt)
  let tag := (header >>> 24).toAddress
  if tag >= Tag.closure.code.toAddress then freeAll (← freeSpecial waiting tag next) else
  let start := waiting.past fieldsAt
  let next ← dropFields start (start + word (header >>> 16 &&& 0xff).toAddress) next
  releaseSaid waiting (header &&& 0xffff).toAddress
  freeAll next

def free (x : Address) : BaseIO Unit := do
  store32 x 0
  freeAll x

/-- In place, as all that counts: only the end of an object is worth a call. -/
@[inline, export lean_dec_ref]
def drop (x : Address) : BaseIO Unit := do
  let count ← load32 x
  guardCount count
  if count == 1 then free x
  else if count != lasting.toUInt32 then store32 x (count - 1)

@[inline, export lean_dec]
def dropValue (x : Address) : BaseIO Unit := do
  unless isSmall x do drop x

@[inline, export lean_inc_ref_n]
def keepMany (x : Address) (more : Address) : BaseIO Unit := do
  let count ← load32 x
  guardCount count
  if count != lasting.toUInt32 then store32 x (count + more.toUInt32)

@[inline, export lean_inc_n]
def keepValueMany (x : Address) (more : Address) : BaseIO Unit := do
  unless isSmall x do keepMany x more

@[inline, export lean_inc_ref]
def keep (x : Address) : BaseIO Unit := keepMany x 1

@[inline, export lean_inc]
def keepValue (x : Address) : BaseIO Unit := keepValueMany x 1

@[inline] def isExclusive (x : Address) : BaseIO Bool := return (← load32 x) == 1

/-! ## Lasting objects

While an object waits for its fields to be marked, its count is a link to the next one with the highest bit set; no
count and no address is that large once shifted. -/

@[inline] def linkBit : UInt32 := 0x80000000
@[inline] def linkTo (x : Address) : UInt32 := linkBit ||| (x >>> 3).toUInt32
@[inline] def linked (link : UInt32) : Address := by_width (link <<< 3) ((link ^^^ linkBit).toUInt64 <<< 3)

partial def markFields (field stop waiting : Address) : BaseIO Address := do
  if field == stop then return waiting
  let x ← load field
  let next := field.past wordBytes
  if isSmall x || x == 0 then markFields next stop waiting else
  let count ← load32 x
  if count == lasting.toUInt32 || count >= linkBit then markFields next stop waiting else
  store32 x (linkTo waiting)
  markFields next stop x

partial def markAll (waiting : Address) : BaseIO Unit := do
  if waiting == 0 then return
  let next := linked (← load32 waiting)
  let tag ← tagOf waiting
  let start := waiting + fieldsStart tag
  let next ← markFields start (start + word (← fieldCount waiting tag)) next
  store32 waiting lasting.toUInt32
  markAll next

@[export lean_mark_persistent]
def markLasting (x : Address) : BaseIO Unit := do
  if isSmall x then return
  if (← load32 x) == lasting.toUInt32 then return
  store32 x (linkTo 0)
  markAll x

/-! ## Constructors -/

/-- What is no pointer takes a multiple of 8 bytes as in Lean's module files, and is zero where nothing is written: so
equal objects are equal byte for byte, wherever they were made. -/
@[export lean_alloc_ctor]
def newConstructor (tag fields scalarBytes : Address) : BaseIO Address := do
  let bytes := fieldsAt.toAddress + word fields + aligned scalarBytes
  let x ← allocate bytes fields tag
  if scalarBytes != 0 then store64 (x + bytes - 8) 0
  return x

/-- The same for a small one whose header is known where it is made. Its last 8 bytes are zero until its fields are
written, whether or not they are numbers; those of an object with one field reach into the header, which comes after. -/
@[export wean_new_small]
def newSmallConstructor (header : UInt32) : BaseIO Address := do
  countBeat
  let bytes := (header &&& 0xffff).toAddress
  let x ← takeSmall bytes
  store64 (x + bytes - 8) 0
  asObject x header

@[inline] def fieldPlace (x index : Address) : Address := (x + word index).past fieldsAt
/-- Where a number stands behind the fields: told as if a field and a `USize` took the same room (`scalarAt` in
Backend/Address.lean). -/
@[inline] def scalarPlace (x words : Address) : BaseIO Address :=
  return (x + words * usizeBytes.toAddress - (← otherOf x) * (usizeBytes - wordBytes).toAddress).past fieldsAt
@[inline] def fieldOf (x index : Address) : BaseIO Address := load (fieldPlace x index)

/-- An object that holds one value. -/
def newWith (tag value : Address) : BaseIO Address := do
  let x ← newConstructor tag 1 0
  store (x.past fieldsAt) value
  return x

def newPair (tag first second : Address) : BaseIO Address := do
  let x ← newConstructor tag 2 0
  store (x.past fieldsAt) first
  store (fieldPlace x 1) second
  return x

/-! ## Boxes of what does not fit into a small number -/

/-- A number of 32 bits is boxed as the natural number it is: so it lies in Lean's module files. With wide addresses it is a
small one. -/
@[export lean_box_uint32]
def boxWord (value : UInt32) : BaseIO Address := do
  if value.toAddress < smallLimit.toAddress then return small value.toAddress
  let x ← allocate (limbsAt.toAddress + word 1) 0 Tag.bigNumber.code.toAddress
  store32 (x.past limbCountAt) 1
  store32 (x.past limbsAt) value
  return x
@[export lean_unbox_uint32]
def unboxWord (x : Address) : BaseIO UInt32 :=
  if isSmall x then return (smallValue x).toUInt32 else load32 (x.past limbsAt)

@[export lean_box_uint64]
def boxLong (value : UInt64) : BaseIO Address := do
  let x ← newConstructor 0 0 8
  store64 (x.past fieldsAt) value
  return x
@[inline, export lean_unbox_uint64] def unboxLong (x : Address) : BaseIO UInt64 := load64 (x.past fieldsAt)
@[export lean_box_usize] def boxSize (value : USize) : BaseIO Address := boxLong value.toUInt64
@[export lean_unbox_usize] def unboxSize (x : Address) : BaseIO USize := return (← unboxLong x).toUSize

@[export lean_box_float]
def boxFloat (value : Float) : BaseIO Address := do
  let x ← newConstructor 0 0 8
  storeFloat (x.past fieldsAt) value
  return x
@[export lean_unbox_float] def unboxFloat (x : Address) : BaseIO Float := loadFloat (x.past fieldsAt)

@[export lean_box_float32]
def boxFloat32 (value : Float32) : BaseIO Address := do
  let x ← newConstructor 0 0 4
  storeFloat32 (x.past fieldsAt) value
  return x
@[export lean_unbox_float32] def unboxFloat32 (x : Address) : BaseIO Float32 := loadFloat32 (x.past fieldsAt)

/-! ## Closures -/

@[export lean_alloc_closure]
def newClosure (function : UInt32) (arity fixed : Address) : BaseIO Address := do
  let x ← allocate (closureValuesAt.toAddress + word fixed) 0 Tag.closure.code.toAddress
  store (x.past functionAt) function.toAddress
  store16 (x.past arityAt) arity
  store16 (x.past fixedAt) fixed
  return x

partial def keepFrom (field stop : Address) : BaseIO Unit := do
  if field == stop then return
  keepValue (← load field)
  keepFrom (field.past wordBytes) stop

/-- Copies the few values of a call word by word, which takes less than the call of the host that `copy` is. -/
@[specialize] partial def moveWords (keepEach : Bool) (first stop to : Address) : BaseIO Unit := do
  if first == stop then return
  let value ← load first
  if keepEach then keepValue value
  store to value
  moveWords keepEach (first.past wordBytes) stop (to.past wordBytes)

/-- Copies the values a closure holds to `to` and takes the caller's hold of the closure away. -/
def takeFixed (closure fixed to : Address) : BaseIO Unit := do
  let values := closure.past closureValuesAt
  let stop := values + word fixed
  if ← isExclusive closure then
    moveWords false values stop to
    release closure
  else
    moveWords true values stop to
    drop closure

partial def dropEach (field stop : Address) : BaseIO Unit := do
  if field == stop then return
  dropValue (← load field)
  dropEach (field.past wordBytes) stop

/-- Calls a closure with the `count` arguments that lie at `argumentsAt`. The values it holds go before them. With more
arguments than it takes, the rest is kept aside and goes to its result. What stands for a proof or a type is applied too, and stays what it is. -/
@[export lean_apply]
partial def apply (closure count : Address) : BaseIO Address := do
  let arguments := argumentsAt.toAddress
  if isSmall closure then
    dropEach arguments (arguments + word count)
    return closure
  let arity ← load16 (closure.past arityAt)
  let fixed ← load16 (closure.past fixedAt)
  let wanted := arity - fixed
  if count < wanted then
    let longer ← newClosure (← load32 (closure.past functionAt)) arity (fixed + count)
    let values := longer.past closureValuesAt
    takeFixed closure fixed values
    moveWords false arguments (arguments + word count) (values + word fixed)
    return longer
  let function ← load32 (closure.past functionAt)
  let start := arguments - word fixed
  if start < sharedEnd.toAddress then trap else
  if count == wanted then
    takeFixed closure fixed start
    callAt start function
  else
    let rest := count - wanted
    let aside ← allocate (fieldsAt.toAddress + word rest) 0 0
    moveWords false (arguments + word wanted) (arguments + word count) (aside.past fieldsAt)
    takeFixed closure fixed start
    let result ← callAt start function
    moveWords false (aside.past fieldsAt) ((aside + word rest).past fieldsAt) arguments
    release aside
    apply result rest

/-- Calls a closure with one value. -/
def applyOne (closure value : Address) : BaseIO Address := do
  store argumentsAt.toAddress value
  apply closure 1

/-- Calls a closure with two values. -/
def applyTwo (closure first second : Address) : BaseIO Address := do
  store argumentsAt.toAddress first
  store (argumentsAt.toAddress.past wordBytes) second
  apply closure 2

/-- Runs an action; its argument is the world, which does not exist. -/
def runAction (action : Address) : BaseIO Address := applyOne action nothing

/-- Calls a closure whose result is an action, and runs that. -/
def applyAndRun (closure value : Address) : BaseIO Address := applyTwo closure value nothing

end Runtime
