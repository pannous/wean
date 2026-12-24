import wean.Runtime.Low

/-! The system's errors as Lean's: which one it is, its numbers, and what `uv_strerror` says of it. -/

namespace Runtime

/-- Which of Lean's errors one becomes. Those that can name a file come first. -/
inductive ErrorKind where
  | alreadyExists | inappropriateType | invalidArgument | noSuchThing | permissionDenied | resourceExhausted
  | interrupted | noFileOrDirectory
  | hardwareFault | illegalOperation | otherError | protocolError | resourceBusy | resourceVanished
  | timeExpired | unsatisfiedConstraints | unsupportedOperation

structure SystemError where
  kind : ErrorKind
  onLinux : UInt32
  onMac : UInt32
  details : String

/-- In the order of their names in POSIX. -/
def systemErrors : Array SystemError := #[
  ⟨.resourceExhausted, 7, 7, "argument list too long"⟩, ⟨.permissionDenied, 13, 13, "permission denied"⟩,
  ⟨.resourceBusy, 98, 48, "address already in use"⟩, ⟨.unsupportedOperation, 99, 49, "address not available"⟩,
  ⟨.unsupportedOperation, 97, 47, "address family not supported"⟩,
  ⟨.resourceExhausted, 11, 35, "resource temporarily unavailable"⟩,
  ⟨.otherError, 114, 37, "connection already in progress"⟩, ⟨.invalidArgument, 9, 9, "bad file descriptor"⟩,
  ⟨.protocolError, 74, 94, "protocol error"⟩, ⟨.resourceBusy, 16, 16, "resource busy or locked"⟩,
  ⟨.otherError, 125, 89, "operation canceled"⟩, ⟨.noSuchThing, 10, 10, "no such process"⟩,
  ⟨.permissionDenied, 103, 53, "software caused connection abort"⟩, ⟨.noSuchThing, 111, 61, "connection refused"⟩,
  ⟨.resourceVanished, 104, 54, "connection reset by peer"⟩, ⟨.resourceBusy, 35, 11, "resource busy or locked"⟩,
  ⟨.invalidArgument, 89, 39, "destination address required"⟩, ⟨.invalidArgument, 33, 33, "invalid argument"⟩,
  ⟨.otherError, 122, 69, "disk quota exceeded"⟩, ⟨.alreadyExists, 17, 17, "file already exists"⟩,
  ⟨.otherError, 14, 14, "bad address in system call argument"⟩, ⟨.permissionDenied, 27, 27, "file too large"⟩,
  ⟨.noSuchThing, 113, 65, "host is unreachable"⟩, ⟨.resourceVanished, 43, 90, "broken pipe"⟩,
  ⟨.invalidArgument, 84, 92, "illegal byte sequence"⟩, ⟨.alreadyExists, 115, 36, "socket is already connected"⟩,
  ⟨.interrupted, 4, 4, "interrupted system call"⟩, ⟨.invalidArgument, 22, 22, "invalid argument"⟩,
  ⟨.hardwareFault, 5, 5, "i/o error"⟩, ⟨.alreadyExists, 106, 56, "socket is already connected"⟩,
  ⟨.inappropriateType, 21, 21, "illegal operation on a directory"⟩,
  ⟨.invalidArgument, 40, 62, "too many symbolic links encountered"⟩,
  ⟨.resourceExhausted, 24, 24, "too many open files"⟩, ⟨.resourceExhausted, 31, 31, "too many links"⟩,
  ⟨.resourceExhausted, 90, 40, "message too long"⟩, ⟨.otherError, 72, 95, "multihop attempted"⟩,
  ⟨.invalidArgument, 36, 63, "name too long"⟩, ⟨.resourceVanished, 100, 50, "network is down"⟩,
  ⟨.resourceVanished, 102, 52, "connection reset by peer"⟩, ⟨.noSuchThing, 101, 51, "network is unreachable"⟩,
  ⟨.resourceExhausted, 23, 23, "file table overflow"⟩, ⟨.resourceExhausted, 105, 55, "no buffer space available"⟩,
  ⟨.unsupportedOperation, 19, 19, "no such device"⟩, ⟨.noFileOrDirectory, 2, 2, "no such file or directory"⟩,
  ⟨.invalidArgument, 8, 8, "exec format error"⟩, ⟨.resourceExhausted, 37, 77, "resource temporarily unavailable"⟩,
  ⟨.resourceVanished, 67, 97, "connection reset by peer"⟩, ⟨.resourceExhausted, 12, 12, "not enough memory"⟩,
  ⟨.noSuchThing, 42, 91, "no data available"⟩, ⟨.unsupportedOperation, 92, 42, "protocol not available"⟩,
  ⟨.resourceExhausted, 28, 28, "no space left on device"⟩, ⟨.unsupportedOperation, 38, 78, "function not implemented"⟩,
  ⟨.invalidArgument, 107, 57, "socket is not connected"⟩, ⟨.inappropriateType, 20, 20, "not a directory"⟩,
  ⟨.unsatisfiedConstraints, 39, 66, "directory not empty"⟩, ⟨.otherError, 131, 104, "state not recoverable"⟩,
  ⟨.invalidArgument, 88, 38, "socket operation on non-socket"⟩,
  ⟨.unsupportedOperation, 95, 45, "operation not supported on socket"⟩,
  ⟨.illegalOperation, 25, 25, "inappropriate ioctl for device"⟩, ⟨.noSuchThing, 6, 6, "no such device or address"⟩,
  ⟨.otherError, 75, 84, "value too large for defined data type"⟩, ⟨.otherError, 130, 105, "previous owner died"⟩,
  ⟨.permissionDenied, 1, 1, "operation not permitted"⟩, ⟨.resourceVanished, 32, 32, "broken pipe"⟩,
  ⟨.protocolError, 71, 100, "protocol error"⟩, ⟨.protocolError, 93, 43, "protocol not supported"⟩,
  ⟨.protocolError, 91, 41, "protocol wrong type for socket"⟩, ⟨.unsupportedOperation, 34, 34, "result too large"⟩,
  ⟨.permissionDenied, 30, 30, "read-only file system"⟩, ⟨.unsupportedOperation, 29, 29, "invalid seek"⟩,
  ⟨.noSuchThing, 3, 3, "no such process"⟩, ⟨.otherError, 116, 70, "stale file handle"⟩,
  ⟨.timeExpired, 110, 60, "connection timed out"⟩, ⟨.resourceBusy, 26, 26, "text file is busy"⟩,
  ⟨.unsupportedOperation, 18, 18, "cross-device link not permitted"⟩]

def SystemError.toError (error : SystemError) (number : UInt32) (file : Option String) : IO.Error :=
  let details := error.details
  match error.kind with
  | .alreadyExists => .alreadyExists file number details
  | .inappropriateType => .inappropriateType file number details
  | .invalidArgument => .invalidArgument file number details
  | .noSuchThing => .noSuchThing file number details
  | .permissionDenied => .permissionDenied file number details
  | .resourceExhausted => .resourceExhausted file number details
  | .interrupted => .interrupted (file.getD "") number details
  | .noFileOrDirectory => .noFileOrDirectory (file.getD "") number details
  | .hardwareFault => .hardwareFault number details
  | .illegalOperation => .illegalOperation number details
  | .otherError => .otherError number details
  | .protocolError => .protocolError number details
  | .resourceBusy => .resourceBusy number details
  | .resourceVanished => .resourceVanished number details
  | .timeExpired => .timeExpired number details
  | .unsatisfiedConstraints => .unsatisfiedConstraints number details
  | .unsupportedOperation => .unsupportedOperation number details

/-- What went wrong, by the system's number. -/
def errorOf (number : UInt32) (file : Option String := none) : BaseIO IO.Error := do
  let isIt : SystemError → Bool ← match ← system with
    | .macArm => pure (·.onMac == number)
    | .linuxArm | .linuxX86 => pure (·.onLinux == number)
  return match systemErrors.find? isIt with
    | some error => error.toError number file
    | none => .otherError number s!"Unknown system error {number}"

def throwLastError (file : Option String := none) : IO α := do throw (← errorOf (← lastError) file)

/-- The end of a function of C that gives -1 when it fails. -/
def finished (result : Address) (file : Option String := none) : IO Unit :=
  if failed result then throwLastError file else pure ()
/-- What a function of C gives, if not -1. -/
def given (result : Wide) (file : Option String := none) : IO Wide :=
  if failedWide result then throwLastError file else pure result

/-- Whether the last function failed only since it would have had to wait. -/
def wouldWait : BaseIO Bool := return (← lastError) == (← numbers).tryAgain

end Runtime
