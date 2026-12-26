import wean.Runtime.Memory

/-!
What the runtime asks of the system: functions of C, called by their names (host/host.c), and the numbers that differ
from one system to the other. An `Address` is a place in the memory and becomes a pointer; a `Wide` is a number or a
pointer of C as it is, and an `int` of C comes back as a `UInt32`.
-/

namespace Runtime
open Backend.Layout

abbrev Wide := UInt64

/-! ## The host's own words -/

/-- The error of the function called last, as C's `errno`. -/
@[extern wasm "wean.error"] opaque lastError : BaseIO UInt32
/-- C's `argv`, which ends with a null pointer. -/
@[extern wasm "wean.arguments"] opaque argumentsPlace : BaseIO Wide
/-- Where C's `environ` stands. -/
@[extern wasm "wean.environment"] opaque environmentPlace : BaseIO Wide
@[extern wasm "wean.system"] opaque systemKind : BaseIO UInt32
/-- Goes on with the stack of this number, which begins with `worker` if it is the next new one. -/
@[extern wasm "wean.switch"] opaque hostSwitch (number : Wide) : BaseIO Unit
/-- Brings the code that begins there in the file into the program, for its data to lie at `data`. -/
@[extern wasm "wean.load"] opaque hostLoad (path : Address) (codeBegins data : Wide) : BaseIO Wide
/-- What `hostLoad` gives, in the order in which the host counts it. -/
inductive Loading where
  | done
  /-- The code was made on another wean. -/
  | otherWean
  /-- A module that it was made with is in no library loaded before: that of `hostLacking`. -/
  | lacking
  /-- The host cannot run it, and `hostLacking` says why. -/
  | unreadable
  deriving BEq
@[extern wasm "wean.lacking"] opaque hostLacking : BaseIO Wide
/-- Makes a library of modules anew, for the wean that runs; gives whether that went well. -/
@[extern wasm "wean.relink"] opaque hostRelink (path : Address) : BaseIO Wide

/-! ## Functions of C -/

namespace C

@[extern wasm "c.read"] opaque read (file : Wide) (to : Address) (count : Wide) : BaseIO Wide
@[extern wasm "c.write"] opaque write (file : Wide) (bytes : Address) (count : Wide) : BaseIO Wide
@[extern wasm "c.lseek"] opaque lseek (file offset origin : Wide) : BaseIO Wide
@[extern wasm "c.open/2"] opaque «open» (path : Address) (how rights : Wide) : BaseIO UInt32
@[extern wasm "c.fcntl/2"] opaque fcntl (file command value : Wide) : BaseIO UInt32
@[extern wasm "c.ftruncate"] opaque ftruncate (file size : Wide) : BaseIO UInt32
@[extern wasm "c.flock"] opaque flock (file how : Wide) : BaseIO UInt32
@[extern wasm "c.isatty"] opaque isatty (file : Wide) : BaseIO UInt32
@[extern wasm "c.mmap"] opaque mmap (place : Address) (size allowed how file offset : Wide) : BaseIO Wide
@[extern wasm "c.poll"] opaque poll (rows : Address) (count milliseconds : Wide) : BaseIO UInt32
@[extern wasm "c.pipe"] opaque pipe (to : Address) : BaseIO UInt32
@[extern wasm "c.dup2"] opaque dup2 (file target : Wide) : BaseIO UInt32

@[extern wasm "c.stat"] opaque stat (path to : Address) : BaseIO UInt32
@[extern wasm "c.lstat"] opaque lstat (path to : Address) : BaseIO UInt32
@[extern wasm "c.chmod"] opaque chmod (path : Address) (rights : Wide) : BaseIO UInt32
@[extern wasm "c.mkdir"] opaque mkdir (path : Address) (rights : Wide) : BaseIO UInt32
@[extern wasm "c.rmdir"] opaque rmdir (path : Address) : BaseIO UInt32
@[extern wasm "c.unlink"] opaque unlink (path : Address) : BaseIO UInt32
@[extern wasm "c.rename"] opaque rename (path target : Address) : BaseIO UInt32
@[extern wasm "c.link"] opaque link (path target : Address) : BaseIO UInt32
@[extern wasm "c.mkstemp"] opaque mkstemp (path : Address) : BaseIO UInt32
@[extern wasm "c.mkdtemp"] opaque mkdtemp (path : Address) : BaseIO Wide
@[extern wasm "c.realpath"] opaque realpath (path to : Address) : BaseIO Wide
@[extern wasm "c.getcwd"] opaque getcwd (to : Address) (room : Wide) : BaseIO Wide
@[extern wasm "c.chdir"] opaque chdir (path : Address) : BaseIO UInt32
@[extern wasm "c.opendir"] opaque opendir (path : Address) : BaseIO Wide
@[extern wasm "c.readdir"] opaque readdir (folder : Wide) : BaseIO Wide
@[extern wasm "c.closedir"] opaque closedir (folder : Wide) : BaseIO UInt32

@[extern wasm "c.sysconf"] opaque sysconf (name : Wide) : BaseIO Wide
@[extern wasm "c.atoi"] opaque atoi (text : Wide) : BaseIO UInt32
@[extern wasm "c.getenv"] opaque getenv (name : Address) : BaseIO Wide
@[extern wasm "c.setenv"] opaque setenv (name value : Address) (replace : Wide) : BaseIO UInt32
@[extern wasm "c.unsetenv"] opaque unsetenv (name : Address) : BaseIO UInt32
@[extern wasm "c.clock_gettime"] opaque clockGettime (clock : Wide) (to : Address) : BaseIO UInt32
@[extern wasm "c.getentropy"] opaque getentropy (to : Address) (count : Wide) : BaseIO UInt32

@[extern wasm "c._exit"] opaque exit (code : Wide) : BaseIO Unit
@[extern wasm "c.signal"] opaque signal (number action : Wide) : BaseIO Wide
@[extern wasm "c.getpid"] opaque getpid : BaseIO UInt32
@[extern wasm "c.fork"] opaque fork : BaseIO UInt32
@[extern wasm "c.setsid"] opaque setsid : BaseIO UInt32
@[extern wasm "c.execvp"] opaque execvp (program arguments : Address) : BaseIO UInt32
@[extern wasm "c.waitpid"] opaque waitpid (process : Wide) (to : Address) (how : Wide) : BaseIO UInt32
@[extern wasm "c.kill"] opaque kill (process signal : Wide) : BaseIO UInt32
@[extern wasm "c.killpg"] opaque killpg (process signal : Wide) : BaseIO UInt32

@[extern wasm "c.strlen"] opaque strlen (text : Wide) : BaseIO Wide
@[extern wasm "c.strdup"] opaque strdup (text : Address) : BaseIO Wide
@[extern wasm "c.free"] opaque free (block : Wide) : BaseIO Unit
/-- From C's memory to the program's. -/
@[extern wasm "c.memcpy"] opaque memcpy (to : Address) (source count : Wide) : BaseIO Wide

end C

/-- What most functions give when they fail. -/
@[inline] def failed (result : UInt32) : Bool := result == 0xffffffff
@[inline] def failedWide (result : Wide) : Bool := result == 0xffffffffffffffff

/-! ## Numbers that all systems share -/

/-- Reading, writing, both, for `open`. -/
@[inline] def readsOnly : Wide := 0
@[inline] def writesOnly : Wide := 1
@[inline] def readsAndWrites : Wide := 2

inductive Origin where
  | start | here | stop
@[inline] def Origin.code (origin : Origin) : Wide := origin.ctorIdx.toUInt64

@[inline] def setFileFlags : Wide := 2
@[inline] def setStateFlags : Wide := 4
@[inline] def closesOnExec : Wide := 1

@[inline] def lockShared : Wide := 1
@[inline] def lockAlone : Wide := 2
@[inline] def lockAtOnce : Wide := 4
@[inline] def lockNone : Wide := 8

@[inline] def waitAtOnce : Wide := 1
@[inline] def killSignal : Wide := 9
@[inline] def pipeSignal : Wide := 13
@[inline] def ignoreSignal : Wide := 1

/-- The most that `getentropy` gives at once. -/
@[inline] def mostEntropy : Address := 256
/-- The most bytes that one `read` or `write` is asked for: macOS refuses counts from `2 ^ 31` on. -/
@[inline] def mostAtOnce : Address := 0x40000000
/-- The longest path of any system, with the byte that ends it. -/
@[inline] def pathRoom : Address := 4096

/-! ## Numbers that differ -/

/-- As the host counts them (`system_kind`), from 1. -/
inductive System where
  | macArm | linuxArm | linuxX86

/-- The parts of C's `stat` and `dirent`, by their places, and how `open` and the clocks are told what to do. -/
structure Numbers where
  creates : Wide
  exclusive : Wide
  empties : Wide
  appends : Wide
  closesOnExec : Wide
  /-- Reading and writing that would wait fails. -/
  neverWaits : Wide
  /-- The error of what fails for that. -/
  tryAgain : UInt32
  /-- For `dlopen`: others find what the library has. -/
  forOthers : Wide
  steadyClock : Wide
  /-- What `sysconf` calls the processors at work. -/
  processorsName : Wide
  stateBytes : Address
  modeAt : Address
  linksAt : Address
  /-- What of the word at `linksAt` is the count. -/
  linksMask : UInt32
  sizeAt : Address
  accessedAt : Address
  modifiedAt : Address
  entryNameAt : Wide

def macNumbers : Numbers := {
  creates := 0x200, exclusive := 0x800, empties := 0x400, appends := 0x8, closesOnExec := 0x1000000, neverWaits := 0x4
  tryAgain := 35, forOthers := 0x8, steadyClock := 6, processorsName := 58, stateBytes := 144, modeAt := 4, linksAt := 6, linksMask := 0xffff, sizeAt := 96, accessedAt := 32
  modifiedAt := 48, entryNameAt := 21 }
def linuxArmNumbers : Numbers := {
  creates := 0x40, exclusive := 0x80, empties := 0x200, appends := 0x400, closesOnExec := 0x80000, neverWaits := 0x800
  tryAgain := 11, forOthers := 0x100, steadyClock := 1, processorsName := 84, stateBytes := 128, modeAt := 16, linksAt := 20, linksMask := 0xffffffff, sizeAt := 48
  accessedAt := 72, modifiedAt := 88, entryNameAt := 19 }
def linuxX86Numbers : Numbers := { linuxArmNumbers with stateBytes := 144, modeAt := 24, linksAt := 16 }

def system : BaseIO System := return match (← systemKind) with
  | 1 => .macArm
  | 2 => .linuxArm
  | _ => .linuxX86

def numbers : BaseIO Numbers := return match ← system with
  | .macArm => macNumbers
  | .linuxArm => linuxArmNumbers
  | .linuxX86 => linuxX86Numbers

def processors : BaseIO UInt32 := return (← C.sysconf (← numbers).processorsName).toUInt32

end Runtime
