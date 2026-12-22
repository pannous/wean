import Runtime.Low

/-! The host's errors as Lean's: which one it is, its number on Linux, and what `uv_strerror` says of it. -/

namespace Runtime

/-- Which of Lean's errors one becomes. Those that can name a file come first. -/
inductive ErrorKind where
  | alreadyExists | inappropriateType | invalidArgument | noSuchThing | permissionDenied | resourceExhausted
  | interrupted | noFileOrDirectory
  | hardwareFault | illegalOperation | otherError | protocolError | resourceBusy | resourceVanished
  | timeExpired | unsatisfiedConstraints | unsupportedOperation

structure HostError where
  kind : ErrorKind
  number : UInt32
  details : String

/-- By WASI's numbers, which follow the names of POSIX in their order; the first one is 1. -/
def hostErrors : Array HostError := #[
  ⟨.resourceExhausted, 7, "argument list too long"⟩, ⟨.permissionDenied, 13, "permission denied"⟩,
  ⟨.resourceBusy, 98, "address already in use"⟩, ⟨.unsupportedOperation, 99, "address not available"⟩,
  ⟨.unsupportedOperation, 97, "address family not supported"⟩,
  ⟨.resourceExhausted, 11, "resource temporarily unavailable"⟩,
  ⟨.noSuchThing, 114, "connection already in progress"⟩, ⟨.invalidArgument, 9, "bad file descriptor"⟩,
  ⟨.protocolError, 74, "protocol error"⟩, ⟨.resourceBusy, 16, "resource busy or locked"⟩,
  ⟨.otherError, 125, "operation canceled"⟩, ⟨.noSuchThing, 10, "no such process"⟩,
  ⟨.permissionDenied, 103, "software caused connection abort"⟩, ⟨.noSuchThing, 111, "connection refused"⟩,
  ⟨.resourceVanished, 104, "connection reset by peer"⟩, ⟨.resourceBusy, 35, "resource busy or locked"⟩,
  ⟨.invalidArgument, 89, "destination address required"⟩, ⟨.invalidArgument, 33, "invalid argument"⟩,
  ⟨.otherError, 122, "disk quota exceeded"⟩, ⟨.alreadyExists, 17, "file already exists"⟩,
  ⟨.otherError, 14, "bad address in system call argument"⟩, ⟨.permissionDenied, 27, "file too large"⟩,
  ⟨.noSuchThing, 113, "host is unreachable"⟩, ⟨.resourceVanished, 43, "broken pipe"⟩,
  ⟨.invalidArgument, 84, "illegal byte sequence"⟩, ⟨.alreadyExists, 115, "socket is already connected"⟩,
  ⟨.interrupted, 4, "interrupted system call"⟩, ⟨.invalidArgument, 22, "invalid argument"⟩,
  ⟨.hardwareFault, 5, "i/o error"⟩, ⟨.alreadyExists, 106, "socket is already connected"⟩,
  ⟨.inappropriateType, 21, "illegal operation on a directory"⟩,
  ⟨.invalidArgument, 40, "too many symbolic links encountered"⟩, ⟨.resourceExhausted, 24, "too many open files"⟩,
  ⟨.resourceExhausted, 31, "too many links"⟩, ⟨.resourceExhausted, 90, "message too long"⟩,
  ⟨.otherError, 72, "multihop attempted"⟩, ⟨.invalidArgument, 36, "name too long"⟩,
  ⟨.resourceVanished, 100, "network is down"⟩, ⟨.resourceVanished, 102, "connection reset by peer"⟩,
  ⟨.noSuchThing, 101, "network is unreachable"⟩, ⟨.resourceExhausted, 23, "file table overflow"⟩,
  ⟨.resourceExhausted, 105, "no buffer space available"⟩, ⟨.unsupportedOperation, 19, "no such device"⟩,
  ⟨.noFileOrDirectory, 2, "no such file or directory"⟩, ⟨.invalidArgument, 8, "exec format error"⟩,
  ⟨.resourceExhausted, 37, "resource temporarily unavailable"⟩, ⟨.resourceVanished, 67, "connection reset by peer"⟩,
  ⟨.resourceExhausted, 12, "not enough memory"⟩, ⟨.noSuchThing, 42, "no data available"⟩,
  ⟨.unsupportedOperation, 92, "protocol not available"⟩, ⟨.resourceExhausted, 28, "no space left on device"⟩,
  ⟨.unsupportedOperation, 38, "function not implemented"⟩, ⟨.invalidArgument, 107, "socket is not connected"⟩,
  ⟨.inappropriateType, 20, "not a directory"⟩, ⟨.unsatisfiedConstraints, 39, "directory not empty"⟩,
  ⟨.otherError, 131, "state not recoverable"⟩, ⟨.invalidArgument, 88, "socket operation on non-socket"⟩,
  ⟨.unsupportedOperation, 95, "operation not supported on socket"⟩,
  ⟨.illegalOperation, 25, "inappropriate ioctl for device"⟩, ⟨.noSuchThing, 6, "no such device or address"⟩,
  ⟨.otherError, 75, "value too large for defined data type"⟩, ⟨.otherError, 130, "previous owner died"⟩,
  ⟨.permissionDenied, 1, "operation not permitted"⟩, ⟨.resourceVanished, 32, "broken pipe"⟩,
  ⟨.protocolError, 71, "protocol error"⟩, ⟨.protocolError, 93, "protocol not supported"⟩,
  ⟨.protocolError, 91, "protocol wrong type for socket"⟩, ⟨.unsupportedOperation, 34, "result too large"⟩,
  ⟨.permissionDenied, 30, "read-only file system"⟩, ⟨.unsupportedOperation, 29, "invalid seek"⟩,
  ⟨.noSuchThing, 3, "no such process"⟩, ⟨.otherError, 116, "stale file handle"⟩,
  ⟨.timeExpired, 110, "connection timed out"⟩, ⟨.resourceBusy, 26, "text file is busy"⟩,
  ⟨.unsupportedOperation, 18, "cross-device link not permitted"⟩,
  ⟨.permissionDenied, 1, "the host has not given the program this right"⟩]

def HostError.toError (error : HostError) (file : Option String) : IO.Error :=
  let (number, details) := (error.number, error.details)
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

/-- What went wrong, by the host's number. -/
def hostError (code : Address) (file : Option String := none) : IO.Error :=
  match hostErrors[code.toNat - 1]? with
  | some error => error.toError file
  | none => .otherError code.toUInt32 s!"unknown error of the host: {code}"

/-- The end of a call of the host: its error, zero for none. -/
def finished (code : Address) (file : Option String := none) : IO Unit :=
  if code == 0 then pure () else throw (hostError code file)

end Runtime
