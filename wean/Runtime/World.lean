import Runtime.Host
import Runtime.Task
import Runtime.Int

/-!
What a program asks about where it runs, the time, chance, and what Lean offers for looking at a program from inside.
-/

namespace Runtime
open Backend.Layout

/-! ## Lean and the platform -/

/-- A word of the Lean that compiles the runtime. -/
macro "compiled " value:ident : term => do
  match value.getId with
  | `major => return Lean.quote Lean.version.major
  | `minor => return Lean.quote Lean.version.minor
  | `patch => return Lean.quote Lean.version.patch
  | `isRelease => return Lean.quote Lean.version.isRelease
  | `special => return Lean.quote Lean.version.specialDesc
  | `hash => return Lean.quote Lean.githash
  | _ => Lean.Macro.throwUnsupported

@[export lean_version_get_major] def major (_ : Unit) : Nat := compiled major
@[export lean_version_get_minor] def minor (_ : Unit) : Nat := compiled minor
@[export lean_version_get_patch] def patch (_ : Unit) : Nat := compiled patch
@[export lean_version_get_is_release] def isRelease (_ : Unit) : Bool := compiled isRelease
@[export lean_version_get_special_desc] def special (_ : Unit) : String := compiled special
/-- As the module files name it. -/
def shortVersion : String :=
  s!"{major ()}.{minor ()}.{patch ()}" ++
    (if special () != "" then "-" ++ special () else if isRelease () then "" else "-pre")
@[export lean_get_githash] def hash (_ : Unit) : String := compiled hash
@[export lean_internal_is_stage0] def isStage0 (_ : Unit) : Bool := false
@[export lean_internal_has_llvm_backend] def hasLlvm (_ : Unit) : Bool := false

@[export lean_system_platform_nbits] def platformBits (_ : Unit) : Address := small (wordBytes * 8).toUSize
@[export lean_system_platform_windows] def isWindows (_ : Unit) : Bool := false
/-! Files, paths and commands are those of the system that the host runs on. -/
@[export lean_system_platform_osx] def isMac (_ : Address) : BaseIO Bool := return (← system) matches .macArm
@[export lean_system_platform_linux] def isLinux (_ : Address) : BaseIO Bool := return !((← system) matches .macArm)
@[export lean_system_platform_emscripten] def isEmscripten (_ : Unit) : Bool := false
@[export lean_system_platform_target] def target (_ : Unit) : String := "wasm32-unknown-wasi"
@[export lean_internal_get_hardware_concurrency] def processors (_ : Unit) : UInt32 := 1

/-! ## Time and chance -/

@[export lean_io_mono_nanos_now] def steadyNanoseconds : BaseIO Nat := return (← nanoseconds .steady).toNat
@[export lean_io_mono_ms_now] def steadyMilliseconds : BaseIO Nat := return (← nanoseconds .steady).toNat / 1000000

/-- The error of a memory that cannot hold what is asked for (`ENOMEM`). -/
def noMemory : UInt32 := 12

/-- The bytes that a function writes into the room it is given; it says how many those are. -/
@[inline] def filled (room : Address) (fill : Address → IO Address) : IO ByteArray := do
  if arrayValuesAt.toUSize + room < room then throw (← errorOf noMemory)
  let x ← newBytes 0 room
  let size ← try fill (arrayValues x)
    catch error =>
      drop x
      throw error
  setArraySize x size
  return valueAt x

/-- The place of bytes for a function of C, as long as that runs. -/
@[inline] def onBytes (bytes : ByteArray) (call : Address → Wide → BaseIO β) : BaseIO β :=
  placed bytes fun bytes => do call (arrayValues bytes) (← arraySize bytes).toUInt64

/-- Bytes of C's memory. -/
def bytesOfC (place : Wide) (size : Address) : IO ByteArray := filled size fun to => do
  discard <| C.memcpy to place size.toUInt64
  return size

/-- The number that begins at a place of the bytes, its lowest byte first. -/
def numberIn (bytes : ByteArray) (start size : Nat) : UInt64 :=
  (bytes.extract start (start + size)).data.foldr (fun byte number => number <<< 8 ||| byte.toUInt64) 0
/-- The bytes of a number, the lowest first. -/
def bytesOfNumber (number : UInt64) (size : Nat) : ByteArray :=
  ⟨.ofFn fun (i : Fin size) => (number >>> (8 * i.val).toUInt64).toUInt8⟩

/-- The text of C that begins at a place of the bytes, at the latest until they end. -/
def textIn (bytes : ByteArray) (start : Nat) : BaseIO String := do
  let rest := bytes.extract start bytes.size
  let size := (rest.data.findIdx? (· == 0)).getD rest.size
  placed rest fun rest => return valueAt (← textOf (arrayValues rest) size.toUSize)

partial def fillByChance (place left : Address) : IO Unit := do
  if left == 0 then return
  let piece := min left mostEntropy
  finished (← C.getentropy place piece.toUInt64)
  fillByChance (place + piece) (left - piece)

@[export lean_io_get_random_bytes]
def randomBytes (count : USize) : IO ByteArray := filled count fun place => do
  fillByChance place count
  return count

/-! ## Bytes of files -/

@[export lean_io_prim_handle_is_tty]
def isTerminal (handle : Address) : BaseIO Bool := return (← C.isatty (← fileOf handle).toUInt64) == 1

/-- Reads until all bytes are there or the file ends; an error counts only where nothing was read before it. -/
partial def readAll (file place size done : Address) : IO Address := do
  if done == size then return done
  let count ← try readSome file (place + done) (size - done)
    catch error => if done == 0 then throw error else pure 0
  if count == 0 then return done else readAll file place size (done + count)

@[export lean_io_prim_handle_read]
def readBytes (handle : Address) (count : USize) : IO ByteArray := do
  let file ← fileOf handle
  filled count fun place => readAll file place count 0

@[export lean_io_prim_handle_write]
def writeBytes (handle bytes : Address) : IO Unit := do
  writeWhole (← fileOf handle) (arrayValues bytes) (← arraySize bytes)

/-! ## The runtime itself -/

@[export lean_io_initializing] def isInitializing : BaseIO Bool := return (← load runningAt) == 0
/-- The start calls it when all initializers have run. A closed pipe is then an error of who writes, no end. -/
@[export wean_initialized] def endInitializing : BaseIO Unit := do
  discard <| C.signal pipeSignal ignoreSignal
  store runningAt 1

@[export lean_io_get_num_heartbeats] def heartbeats : BaseIO Nat := return (← load64 heartbeatsAt.toUSize).toNat
@[export lean_io_set_heartbeats] def setHeartbeats (count : Nat) : BaseIO Unit := store64 heartbeatsAt.toUSize count.toUInt64
@[export lean_io_get_tid] def threadId : BaseIO UInt64 := return (← threadNumber).toUInt64
@[export lean_io_process_get_pid] def processId : BaseIO UInt32 := C.getpid
@[export lean_io_force_exit] def forceExit (code : UInt8) : BaseIO Address := exit code

@[export lean_runtime_mark_multi_threaded] def markShared (x : Address) : BaseIO Address := return x
@[export lean_runtime_mark_persistent]
def markForever (x : Address) : BaseIO Address := do
  markLasting x
  return x
@[export lean_runtime_forget] def forgetValue (_ : Address) : BaseIO Unit := pure ()
@[export lean_runtime_hold] def holdValue (_ : Address) : BaseIO Unit := pure ()

/-- Three digits, as `std::setprecision(3)` writes them. -/
def threeDigits (thousandths : Nat) : String :=
  let digits := 3 - min 3 (toString (thousandths / 1000)).length
  let unit := 10 ^ (3 - digits)
  let rounded := (thousandths + unit / 2) / unit
  let whole := rounded / 10 ^ digits
  let rest := toString (rounded % 10 ^ digits + 10 ^ digits)
  let rest := ((rest.drop 1).dropEndWhile '0').toString
  if thousandths < 1000 || rest.isEmpty then
    if rest.isEmpty then toString whole else s!"{whole}.{rest}"
  else s!"{whole}.{rest}"

@[export lean_io_timeit]
unsafe def timeAction (message action : Address) : BaseIO Address := do
  keep message
  let message : String ← valueNow message
  let start ← nanoseconds .steady
  let result ← runAction action
  let taken := ((← nanoseconds .steady) - start).toNat
  let (amount, unit) := if taken < 1000000000 then (taken / 1000, "ms") else (taken / 1000000, "s")
  report s!"{message} {threeDigits amount}{unit}"
  return result

@[export lean_io_allocprof]
def countAllocations (_ : Address) (action : Address) : BaseIO Address := runAction action

/-- What the options say of a profile is not measured: no task has a time, and there are none to display. -/
@[export lean_profileit]
def profile (_category _options action declaration : Address) : BaseIO Address := do
  dropValue declaration
  applyOne action nothing
@[export lean_display_cumulative_profiling_times] def displayTimes : BaseIO Unit := pure ()

/-! ## Looking inside -/

@[export lean_dbg_trace]
def trace (message : String) (closure : Address) : BaseIO Address := do
  report message
  applyOne closure nothing

@[export lean_dbg_trace_if_shared]
def traceIfShared (message x : Address) : BaseIO Address := do
  unless ← pure (isSmall x) <||> isExclusive x do
    keep message
    report ("shared RC " ++ valueAt message)
  return x

@[export lean_dbg_stack_trace] def traceStack (closure : Address) : BaseIO Address := applyOne closure nothing
@[export lean_ptr_addr] def addressWord (x : Address) : USize := x
@[export lean_is_exclusive_obj] def isExclusiveValue (x : Address) : BaseIO Bool := do
  if isSmall x then return false else isExclusive x
@[export lean_is_scalar] def isSmallValue (x : Address) : BaseIO Bool := do
  dropValue x
  return isSmall x
@[export lean_void_mk] def noValue (x : Address) : BaseIO Address := do
  dropValue x
  return nothing

@[export lean_sorry]
def useSorry (_ : UInt8) : BaseIO Address := do
  stopWith "INTERNAL PANIC: executed 'sorry'"
  return nothing

/-! ## Names -/

/-- The hash of a name stands behind its two fields. -/
@[inline] def nameHash (x : Address) : BaseIO UInt64 := load64 (fieldPlace x 2)

/-- Compares what the names have besides the part before, then that part. -/
partial def sameNames (a b : Address) : BaseIO Bool := do
  if a == b then return true
  if isSmall a || isSmall b then return false
  let tag ← tagOf a
  if tag != (← tagOf b) || (← nameHash a) != (← nameHash b) then return false
  let (last, other) := (← fieldOf a 1, ← fieldOf b 1)
  if !(← if tag == 1 then textEqual last other else natEqual last other) then return false
  sameNames (← fieldOf a 0) (← fieldOf b 0)

@[export lean_name_eq] def nameEqual (a b : Address) : BaseIO Bool := sameNames a b

end Runtime
