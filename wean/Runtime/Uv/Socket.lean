import wean.Runtime.Uv.Net
import wean.Runtime.Uv.Loop

/-!
What sockets of both kinds share: they are opened when it is known for which family of addresses, wait for one thing to
read, and write one thing after the other.
-/

namespace Runtime.Uv
open Backend.Layout Std.Net

/-! ## Waiting for a file -/

/-- What waits, if something does. -/
abbrev Slot := IO.Ref (Option Watch)

def Slot.isBusy (slot : Slot) : BaseIO Bool := return (← slot.get).isSome
def Slot.stop (slot : Slot) : BaseIO Unit := do if let some watch := ← slot.swap none then watch.stop

/-- What a function of C gives; none if it would have to wait. -/
def unlessWaits (result : Wide) : IO (Option Wide) := do
  if !failedWide result then return some result
  if ← wouldWait then return none else throwLastError
@[inline] def wide (result : UInt32) : Wide := if failed result then 0xffffffffffffffff else result.toUInt64

/-- An open file, which is closed with its last owner. -/
private opaque OwnedFile : NonemptyType.{0}
def File : Type := OwnedFile.type
instance : Nonempty File := OwnedFile.property

/-- Something to write: what is tried until it no longer has to wait, and what is done then. -/
structure Job where
  step : IO (Option Unit)
  finish : Except IO.Error Unit → BaseIO Unit

structure Socket where
  kind : Wide
  file : IO.Ref (Option File)
  family : IO.Ref AddressFamily
  /-- What is to be set as soon as there is a file. -/
  settings : IO.Ref (Array (IO Unit))
  jobs : IO.Ref (Array Job)
  /-- Jobs wait for more than the file, as for a connection. -/
  isHeld : IO.Ref Bool
  writing : Slot
  reading : Slot
deriving Nonempty

namespace Socket

def new (kind : Wide) : BaseIO Socket := return {
  kind, file := ← IO.mkRef none, family := ← IO.mkRef .ipv4, settings := ← IO.mkRef #[], jobs := ← IO.mkRef #[]
  isHeld := ← IO.mkRef false, writing := ← IO.mkRef none, reading := ← IO.mkRef none }

/-- The number of its file; as long as there is none, that of no file, which the system refuses. -/
def number (socket : Socket) : BaseIO UInt32 := do
  match ← socket.file.get with
  | some file => placed file fileOf
  | none => return noFile
@[inline] def numberWide (socket : Socket) : BaseIO Wide := return (← socket.number).toUInt64

/-! ## Settings -/

def set (socket : Socket) (setting : Setting) (value : ByteArray) : IO Unit := do
  finished (← onBytes value (C.setsockopt (← socket.numberWide) setting.level setting.name))
/-- A number as C's `int`. -/
def bytesOf32 (value : UInt32) : ByteArray := ⟨#[(0 : UInt32), 8, 16, 24].map fun shift => (value >>> shift).toUInt8⟩
def setNumber (socket : Socket) (setting : Setting) (value : UInt32) : IO Unit := socket.set setting (bytesOf32 value)

def general (name : NetNumbers → Wide) : BaseIO Setting := do
  let numbers ← netNumbers
  return ⟨numbers.socketLevel, name numbers⟩
def ofFamily (socket : Socket) (name : NetNumbers → FamilySetting) : BaseIO Setting := do
  let setting := name (← netNumbers)
  return match ← socket.family.get with
    | .ipv4 => ⟨ipLevel, setting.v4⟩
    | .ipv6 => ⟨ip6Level, setting.v6⟩

/-- Sets it now, or once there is a file. -/
def setWhenOpen (socket : Socket) (act : Socket → IO Unit) : IO Unit := do
  if (← socket.file.get).isSome then act socket else
  -- without the reference to the settings themselves
  let bare := { socket with settings := ← IO.mkRef #[] }
  socket.settings.modify (·.push (act bare))

/-- Whether a connection is there; none if it is still to come. -/
def connected? (socket : Socket) : IO (Option Unit) := do
  store32 rowAt 4
  store32 (rowAt + 4) 0
  let setting ← general (·.pendingError)
  finished (← C.getsockopt (← socket.numberWide) setting.level setting.name (rowAt + 4) rowAt)
  let error := (← load32 (rowAt + 4))
  if error == 0 then return some ()
  if error == (← Fault.inProgress.number) then return none else throw (← errorOf error)

/-! ## Opening -/

/-- Takes over a file the system has just opened. -/
def adopt (socket : Socket) (number : UInt32) (family : AddressFamily) : IO Unit := do
  socket.file.set (some (valueAt (← newHandle number)))
  socket.family.set family
  finished (← C.fcntl number.toUInt64 setFileFlags closesOnExec)
  finished (← C.fcntl number.toUInt64 setStateFlags (← numbers).neverWaits)
  if let some name := (← netNumbers).neverSignals then socket.setNumber (← general fun _ => name) 1
  for setting in ← socket.settings.swap #[] do setting

/-- Opens the file, if there is none; says whether it did. -/
def openFor (socket : Socket) (family : AddressFamily) : IO Bool := do
  if (← socket.file.get).isSome then return false
  let number ← C.socket (AddressFamily.code (← netNumbers) family) socket.kind 0
  finished number
  socket.adopt number family
  return true

def bind (socket : Socket) (address : SocketAddress) (sharing : NetNumbers → Wide) : IO Unit := do
  discard <| socket.openFor (familyOf address)
  socket.setNumber (← general sharing) 1
  if failed (← onBytes (bytesOfAddress (← netNumbers) address) (C.bind (← socket.numberWide))) then
    if ← Fault.wrongFamily.isLast then Fault.invalid.throw else throwLastError

def ownAddress (socket : Socket) : IO SocketAddress := do addressGiven (C.getsockname (← socket.numberWide))
def otherAddress (socket : Socket) : IO SocketAddress := do addressGiven (C.getpeername (← socket.numberWide))

/-! ## Reading and writing -/

/-- Tries something each time the file is ready, until it no longer has to wait. The action keeps the socket. -/
partial def whenReady (socket : Socket) (slot : Slot) (direction : Direction) (step : IO (Option α))
    (finish : Except IO.Error α → BaseIO Unit) : BaseIO Unit := do
  slot.set <| some <| ← watchFile (← socket.number) direction do
    match ← step.toBaseIO with
    | .ok none => whenReady socket slot direction step finish
    | .ok (some value) => end_ (.ok value)
    | .error error => end_ (.error error)
where
  end_ (result : Except IO.Error α) : BaseIO Unit := do
    slot.set none
    finish result

/-- A promise of what is read as soon as there is something. -/
def read [Nonempty α] (socket : Socket) (step : IO (Option α)) : IO (IO.Promise (Except IO.Error α)) := do
  if ← socket.reading.isBusy then Fault.alreadyBegun.throw
  let promise ← IO.Promise.new
  socket.whenReady socket.reading .reading step promise.resolve
  return promise

/-- Up to `size` bytes, by a function that says how many it wrote; none if it would have to wait. -/
def receive (size : UInt64) (call : Address → IO (Option Wide)) : IO (Option ByteArray) := do
  if size == 0 then Fault.noBuffer.throw
  if size.toAddress.toUInt64 != size then throw (← errorOf noMemory)
  let waits ← IO.mkRef false
  let bytes ← filled size.toAddress fun place => do
    match ← call place with
    | some count => return count.toAddress
    | none => do waits.set true; return 0
  return if ← waits.get then none else some bytes

/-- Does the jobs in their order, as far as none has to wait. -/
partial def work (socket : Socket) : BaseIO Unit := do
  if (← socket.isHeld.get) || (← socket.writing.isBusy) then return
  let some job := (← socket.jobs.get)[0]? | return
  match ← job.step.toBaseIO with
  | .ok none => socket.whenReady socket.writing .writing job.step (finish job)
  | .ok (some _) => finish job (.ok ())
  | .error error => finish job (.error error)
where
  finish (job : Job) (result : Except IO.Error Unit) : BaseIO Unit := do
    socket.jobs.modify fun jobs => jobs.extract 1
    job.finish result
    work socket

def write (socket : Socket) (step : IO (Option Unit)) : IO (IO.Promise (Except IO.Error Unit)) := do
  let promise ← IO.Promise.new
  socket.jobs.modify (·.push { step, finish := promise.resolve })
  socket.work
  return promise

/-- Gives up all jobs. -/
def cancelJobs (socket : Socket) : BaseIO Unit := do
  for job in ← socket.jobs.swap #[] do job.finish (.error (← Fault.canceled.error))

/-- What was given in pieces goes as one. -/
def joined (pieces : Array ByteArray) : ByteArray :=
  if h : pieces.size = 1 then pieces[0] else pieces.foldl (· ++ ·) .empty

end Socket
end Runtime.Uv
