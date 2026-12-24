import wean.Runtime.Uv.Loop
import wean.Runtime.File
import Std.Internal.UV.System

/-!
What libuv tells of the machine, the user and the program (lean/src/runtime/uv/system.cpp, and libuv's darwin.c, linux.c
and core.c).
-/

namespace Runtime
namespace C
@[extern wasm "c.getppid"] opaque getppid : BaseIO Address
@[extern wasm "c.geteuid"] opaque geteuid : BaseIO UInt32
@[extern wasm "c.getpwuid"] opaque getpwuid (user : Wide) : BaseIO Wide
@[extern wasm "c.getgrgid"] opaque getgrgid (group : Wide) : BaseIO Wide
@[extern wasm "c.gethostname"] opaque gethostname (to : Address) (room : Wide) : BaseIO Address
@[extern wasm "c.uname"] opaque uname (to : Address) : BaseIO Address
@[extern wasm "c.getpriority"] opaque getpriority (kind process : Wide) : BaseIO Address
@[extern wasm "c.setpriority"] opaque setpriority (kind process priority : Wide) : BaseIO Address
@[extern wasm "c.getrusage"] opaque getrusage (whose : Wide) (to : Address) : BaseIO Address
@[extern wasm "c.getrlimit"] opaque getrlimit (what : Wide) (to : Address) : BaseIO Address
@[extern wasm "c.sysctlbyname"]
opaque sysctlbyname (name to size : Address) (new newSize : Wide) : BaseIO Address
@[extern wasm "c.mach_host_self"] opaque machHostSelf : BaseIO Address
@[extern wasm "c.task_self_trap"] opaque taskSelf : BaseIO Address
@[extern wasm "c.host_statistics"]
opaque hostStatistics (host kind : Wide) (to count : Address) : BaseIO Address
@[extern wasm "c.host_processor_info"]
opaque hostProcessorInfo (host kind : Wide) (processors info words : Address) : BaseIO Address
@[extern wasm "c.vm_deallocate"] opaque vmDeallocate (task place size : Wide) : BaseIO Address
/-- From the program's memory to C's. -/
@[extern wasm "c.memmove"] opaque memmove (to : Wide) (source : Address) (count : Wide) : BaseIO Wide
end C

namespace Uv
open Backend.Layout Std.Internal.UV.System

/-! ## The program's title -/

/-- The words that the program was called with, as they stand in C's memory: there other programs read its title. -/
structure Title where
  place : Wide
  room : Nat
  text : String

initialize titleSet : IO.Ref (Option Title) ← IO.mkRef none

@[export lean_uv_get_process_title]
def title : IO String := do
  if let some title := ← titleSet.get then return title.text
  let name ← pointerAt (← argumentsPlace)
  if name == 0 then return "" else return valueAt (← textOfC name)

/-- Gives each word a new place, so that the title can take the old ones; and says where those ended. -/
partial def moveWords (row stop : Wide) : BaseIO Wide := do
  let word ← pointerAt row
  if word == 0 then return stop
  let text : String := valueAt (← textOfC word)
  let stop := word + (← C.strlen word) + 1
  store64 rowAt (← placed text fun text => C.strdup (textBytes text))
  discard <| C.memmove row rowAt pointerBytes
  moveWords (row + pointerBytes) stop

/-- The start of a text, at most so many bytes of it and no part of a character. -/
def startOf (text : String) (room : Nat) : String :=
  (text.foldl (fun (start, size) char =>
    let size := size + char.utf8Size
    (if size ≤ room then start.push char else start, size)) ("", 0)).1

@[export lean_uv_set_process_title]
def setTitle (title : Address) : IO Unit := do
  let title : String ← borrowed title
  if title.contains '\x00' then throw (.invalidArgument title 22 "string contains NUL bytes")
  let (place, room) ← match ← titleSet.get with
    | some title => pure (title.place, title.room)
    | none => do
      let row ← argumentsPlace
      let place ← pointerAt row
      pure (place, ((← moveWords row place) - place).toNat)
  let text := startOf title (room - 1)
  discard <| onBytes (text.toUTF8 ++ ⟨.replicate (room - text.utf8ByteSize) 0⟩) fun bytes size =>
    C.memmove place bytes size
  titleSet.set (some { place, room, text })

/-! ## Processes -/

@[export lean_uv_os_getpid] def process : IO UInt64 := return (← C.getpid).toUInt64
@[export lean_uv_os_getppid] def parent : IO UInt64 := return (← C.getppid).toUInt64

@[inline] def ofProcess : Wide := 0
@[inline] def noSuchProcess : UInt32 := 3

/-- As -1 is a priority too, the process is asked for itself where that comes. -/
@[export lean_uv_os_getpriority]
def priority (process : UInt64) : IO Int64 := do
  let result ← C.getpriority ofProcess process
  if failed result && failed (← C.kill process 0) && (← lastError) == noSuchProcess then throwLastError
  return result.toInt32.toInt64

@[export lean_uv_os_setpriority]
def setPriority (process : UInt64) (priority : Int64) : IO Unit := do
  let priority := priority.toInt32
  if priority < -20 || priority > 19 then throw (← errorOf 22)
  finished (← C.setpriority ofProcess process priority.toInt64.toUInt64)

/-- C's `rusage`: two times of seconds and microseconds, then the counts. -/
def usageBytes : Address := 144
def usageCountsAt : Nat := 32

@[export lean_uv_getrusage]
def usage : IO RUsage := do
  let bytes ← filled usageBytes fun to => do
    finished (← C.getrusage 0 to)
    return usageBytes
  let milliseconds (start : Nat) := numberIn bytes start 8 * 1000 + numberIn bytes (start + 8) 4 / 1000
  let count (index : Nat) := numberIn bytes (usageCountsAt + 8 * index) 8
  -- the Mac counts it in bytes
  let maxRSS := match ← system with
    | .macArm => count 0 / 1024
    | .linuxArm | .linuxX86 => count 0
  return {
    userTime := milliseconds 0, systemTime := milliseconds 16, maxRSS, ixRSS := count 1, idRSS := count 2, isRSS := count 3
    minFlt := count 4, majFlt := count 5, nSwap := count 6, inBlock := count 7, outBlock := count 8, msgSent := count 9
    msgRecv := count 10, signals := count 11, voluntaryCS := count 12, involuntaryCS := count 13 }

@[export lean_uv_exepath] def executable : IO String := programPath

/-! ## Folders and the environment -/

@[export lean_uv_cwd] def folder : IO String := currentFolder
@[export lean_uv_chdir] def setFolder (path : Address) : IO Unit := onBorrowed path C.chdir
@[export lean_uv_os_tmpdir] def folderForAWhile : IO String := temporaryFolder

@[export lean_uv_os_environ]
def environment : IO (Array (String × String)) := do
  let first ← pointerAt (← environmentPlace)
  if first == 0 then return #[]
  return (← textsFrom first).toArray.filterMap fun entry => match entry.splitOn "=" with
    | name :: value@(_ :: _) => some (name, "=".intercalate value)
    | _ => none

/-- An error of a name or value with a zero byte, which C would take to end there. -/
def plain (text : String) : IO Unit := do
  if text.contains '\x00' then throw (.invalidArgument text 22 "string contains NUL bytes")

@[export lean_uv_os_getenv]
def variableOf (name : Address) : IO (Option String) := do
  if (← borrowed (α := String) name).contains '\x00' then return none else variable? name

@[export lean_uv_os_setenv]
def setVariable (name value : Address) : IO Unit := do
  plain (← borrowed name)
  plain (← borrowed value)
  finished (← C.setenv (textBytes name) (textBytes value) 1)

@[export lean_uv_os_unsetenv]
def unsetVariable (name : Address) : IO Unit := do
  plain (← borrowed name)
  finished (← C.unsetenv (textBytes name))

/-! ## Users -/

/-- Where the parts of C's `passwd` and `group` stand. -/
structure UserNumbers where
  folderAt : Wide
  shellAt : Wide
def userNumbers : BaseIO UserNumbers := return match ← system with
  | .macArm => { folderAt := 48, shellAt := 56 }
  | .linuxArm | .linuxX86 => { folderAt := 32, shellAt := 40 }
def userAt : Wide := 16
def userGroupAt : Wide := 20
def groupAt : Wide := 16
def membersAt : Wide := 24

/-- The error of what is not there (`ENOENT`). -/
def notThere : UInt32 := 2

def textBehind (place : Wide) : BaseIO String := do return valueAt (← textOfC (← pointerAt place))

def currentUser : IO PasswdInfo := do
  let entry ← C.getpwuid (← C.geteuid).toUInt64
  if entry == 0 then throw (← errorOf notThere)
  let numbers ← userNumbers
  return {
    username := ← textBehind entry, uid := some (← numberAt (entry + userAt) 4)
    gid := some (← numberAt (entry + userGroupAt) 4), shell := some (← textBehind (entry + numbers.shellAt))
    homedir := some (← textBehind (entry + numbers.folderAt)) }
@[export lean_uv_os_get_passwd] def user : IO PasswdInfo := currentUser

@[export lean_uv_os_get_group]
def group (number : UInt64) : IO (Option GroupInfo) := do
  let entry ← C.getgrgid number
  if entry == 0 then return none
  return some {
    groupname := ← textBehind entry, gid := ← numberAt (entry + groupAt) 4
    members := (← textsFrom (← pointerAt (entry + membersAt))).toArray }

@[export lean_uv_os_homedir]
def homeFolder : IO String := do
  if let some folder := ← placed "HOME" variable? then return folder
  return (← currentUser).homedir.getD ""

/-! ## The machine -/

/-- Longer than any name of a machine. -/
def hostRoom : Address := 1025

@[export lean_uv_os_gethostname]
def hostName : IO String := do
  let bytes ← filled hostRoom fun to => do
    finished (← C.gethostname to hostRoom.toUInt64)
    return hostRoom
  textIn bytes 0

@[export lean_uv_os_uname]
def machineNames : IO UnameInfo := do
  -- so many bytes for each of C's texts
  let each := match ← system with
    | .macArm => 256
    | .linuxArm | .linuxX86 => 65
  let room : Address := 6 * each.toUInt32
  let bytes ← filled room fun to => do
    finished (← C.uname to)
    return room
  let name (index : Nat) := textIn bytes (index * each)
  return { sysname := ← name 0, release := ← name 2, version := ← name 3, machine := ← name 4 }

@[export lean_uv_hrtime] def steadyTime : IO UInt64 := nanoseconds .steady

@[export lean_uv_random]
def random (size : UInt64) : IO (IO.Promise (Except IO.Error ByteArray)) := do
  let most := 0x7fffffff
  let tooBig := 7
  if size > most then throw (← errorOf tooBig)
  promised (randomBytes size.toUSize)

/-! ### What the Mac says of itself -/

/-- A value of the system by its name, of so many bytes at most. -/
def systemValue (name : String) (room : Address) : IO ByteArray := filled room fun to => do
  store64 rowAt room.toUInt64
  finished (← placed name fun name => C.sysctlbyname (textBytes name) to rowAt 0 0)
  load rowAt
def systemNumber (name : String) : IO UInt64 := return numberIn (← systemValue name 8) 0 8

/-- What stands in the row of the memory's counts of pages, each of 4 bytes. -/
inductive PageCount where
  | free | active | inactive | wired | filled | reactivated | pagedIn | pagedOut | faults | copied | lookups | hits
  | purgeable | purges | speculative
def pageCounts : Nat := PageCount.speculative.ctorIdx + 1
def memoryKind : Wide := 2

/-- The bytes of the pages of some kinds. -/
def bytesOfPages (kinds : List PageCount) : IO UInt64 := do
  let room := 4 * pageCounts.toUInt32
  let counts ← Runtime.filled room fun to => do
    store rowAt pageCounts.toUInt32
    if (← C.hostStatistics (← C.machHostSelf).toUInt64 memoryKind to rowAt) == 0 then return room else return 0
  let pages := kinds.foldl (fun sum kind => sum + numberIn counts (4 * kind.ctorIdx) 4) 0
  return pages * (← systemNumber "hw.pagesize")

/-- Both systems count the time of processors in hundredths of a second. -/
def millisecondsOfTick : UInt64 := 10
def processorLoad : Wide := 2
/-- Where nothing says how fast it is, as on Arm; libuv takes the same. -/
def usualHertz : UInt64 := 2400000000

def processorsOfMac : IO (Array CPUInfo) := do
  let model ← (do return ← systemValue "machdep.cpu.brand_string" 512) <|> systemValue "hw.model" 512
  let model ← textIn model 0
  let hertz ← systemNumber "hw.cpufrequency" <|> pure usualHertz
  -- the place of the table, how many processors, and how many words in all
  let answer ← filled 16 fun to => do
    if (← C.hostProcessorInfo (← C.machHostSelf).toUInt64 processorLoad (to + 8) to (to + 12)) != 0 then
      throw (← errorOf 22)
    return 16
  let place := numberIn answer 0 8
  let count := (numberIn answer 8 4).toNat
  let size := 4 * numberIn answer 12 4
  let table ← bytesOfC place size.toUInt32
  discard <| C.vmDeallocate (← C.taskSelf).toUInt64 place size
  return .ofFn fun (processor : Fin count) =>
    let time (index : Nat) := numberIn table (4 * (4 * processor + index)) 4 * millisecondsOfTick
    { model, speed := hertz / 1000000, times := { user := time 0, sys := time 1, idle := time 2, nice := time 3, irq := 0 } }

/-! ### What Linux says of itself, in files -/

def linesOf (file : String) : IO (List String) := do
  -- such a file has no size before it is read
  return ((← IO.FS.withFile file .read fun handle => handle.readToEnd).splitOn "\n")

/-- The number of a file that has just one; `max` is the greatest. Zero where there is no such file. -/
def numberInFile (file : String) : BaseIO UInt64 := do
  let some (line :: _) := (← (linesOf file).toBaseIO).toOption | return 0
  if line == "max" then return .ofNat (UInt64.size - 1)
  return ((line.takeWhile Char.isDigit).toString.toNat?.getD 0).toUInt64

/-- The value of a line that begins with this name and a colon, white space not counted. -/
def valueOf? (name : String) (lines : List String) : Option String := lines.findSome? fun line =>
  match line.splitOn ":" with
  | first :: rest@(_ :: _) => if first.trimAscii == name then some (":".intercalate rest).trimAscii.toString else none
  | _ => none

/-- A line of /proc/meminfo, which counts in kB. -/
def memoryLine (name : String) : BaseIO UInt64 := do
  let lines := (← (linesOf "/proc/meminfo").toBaseIO).toOption.getD []
  let amount := ((valueOf? name lines).getD "").takeWhile Char.isDigit
  return (amount.toString.toNat?.getD 0).toUInt64 * 1024

/-- Names of Arm's processors by their number (`CPU part`), as libuv has them. -/
def armModels : List (String × String) := [
  ("0xd01", "Cortex-A32"), ("0xd03", "Cortex-A53"), ("0xd04", "Cortex-A35"), ("0xd05", "Cortex-A55"),
  ("0xd06", "Cortex-A65"), ("0xd07", "Cortex-A57"), ("0xd08", "Cortex-A72"), ("0xd09", "Cortex-A73"),
  ("0xd0a", "Cortex-A75"), ("0xd0b", "Cortex-A76"), ("0xd0c", "Neoverse-N1"), ("0xd0d", "Cortex-A77"),
  ("0xd0e", "Cortex-A76AE"), ("0xd41", "Cortex-A78"), ("0xd42", "Cortex-A78AE"), ("0xd4a", "Neoverse-E1"),
  ("0xd4b", "Cortex-A78C"), ("0xd4f", "Neoverse-V2")]

def processorsOfLinux : IO (Array CPUInfo) := do
  let described := (← (linesOf "/proc/cpuinfo").toBaseIO).toOption.getD []
  let blocks := described.splitOnP String.isEmpty
  let modelOf (processor : String) : Option String := do
    let block ← blocks.find? (valueOf? "processor" · == some processor)
    valueOf? "model name" block <|> (valueOf? "CPU part" block).bind (armModels.lookup ·)
  let mut processors := #[]
  for line in ← linesOf "/proc/stat" do
    let first :: numbers := line.splitOn " " | continue
    let processor := (first.drop 3).toString
    unless first.startsWith "cpu" && processor.isNat do continue
    let kilohertz ← numberInFile s!"/sys/devices/system/cpu/cpu{processor}/cpufreq/scaling_cur_freq"
    let time (index : Nat) := ((numbers[index]?.bind String.toNat?).getD 0).toUInt64 * millisecondsOfTick
    processors := processors.push {
      model := (modelOf processor).getD "unknown", speed := kilohertz / 1000
      times := { user := time 0, nice := time 1, sys := time 2, idle := time 3, irq := time 5 } }
  return processors

/-- What a group of processes may use and uses, by the names of the files of both kinds of groups. -/
structure MemoryGroup where
  high : UInt64
  most : UInt64
  used : UInt64

/-- The greatest limit that the older kind of groups can name, a whole number of pages: it is none. -/
def isNoLimit (limit : UInt64) : Bool := limit ≥ 0x7fffffffffff0000

def memoryGroup? : IO (Option MemoryGroup) := do
  let some lines := (← (linesOf "/proc/self/cgroup").toBaseIO).toOption | return none
  let read (folder high most used : String) : BaseIO MemoryGroup := do
    return { high := ← numberInFile s!"{folder}/{high}", most := ← numberInFile s!"{folder}/{most}"
             used := ← numberInFile s!"{folder}/{used}" }
  if let some path := lines.head?.bind (·.dropPrefix? "0::/") then
    return some (← read s!"/sys/fs/cgroup/{path}" "memory.high" "memory.max" "memory.current")
  let readOlder (folder : String) :=
    read folder "memory.soft_limit_in_bytes" "memory.limit_in_bytes" "memory.usage_in_bytes"
  let root := "/sys/fs/cgroup/memory"
  let own := lines.findSome? fun line => match line.splitOn ":memory:/" with
    | [_, path] => some path
    | _ => none
  if let some path := own then
    let group ← readOlder s!"{root}/{path}"
    if group.high != 0 && group.most != 0 then return some group
  return some (← readOlder root)

/-- The limit of a group, zero for none that is known. -/
def MemoryGroup.limit (group : MemoryGroup) : UInt64 :=
  let named (limit : UInt64) := if isNoLimit limit then .ofNat (UInt64.size - 1) else limit
  if group.high == 0 || group.most == 0 then 0 else min (named group.high) (named group.most)

/-! ### Both -/

@[export lean_uv_cpu_info]
def processorsKnown : IO (Array CPUInfo) := do
  match ← system with
  | .macArm => processorsOfMac
  | .linuxArm | .linuxX86 => processorsOfLinux

/-- The seconds since the machine began. -/
@[export lean_uv_uptime]
def timeUp : IO UInt64 := do
  match ← system with
  | .macArm => return (← nanoseconds .real) / nanosecondsOfSecond - numberIn (← systemValue "kern.boottime" 16) 0 8
  | .linuxArm | .linuxX86 => numberInFile "/proc/uptime"

def memoryFree : IO UInt64 := do
  match ← system with
  | .macArm => bytesOfPages [.free]
  | .linuxArm | .linuxX86 => memoryLine "MemAvailable"
@[export lean_uv_get_free_memory] def freeBytes : IO UInt64 := memoryFree

def memoryInAll : IO UInt64 := do
  match ← system with
  | .macArm => systemNumber "hw.memsize"
  | .linuxArm | .linuxX86 => memoryLine "MemTotal"
@[export lean_uv_get_total_memory] def allBytes : IO UInt64 := memoryInAll

/-- The smaller of two limits, of which zero is none. -/
def smallerLimit (a b : UInt64) : UInt64 := if a == 0 then b else if b == 0 then a else min a b

/-- A limit that the system sets the program, zero for none. -/
def limitOf (what : Wide) : IO UInt64 := do
  let bytes ← filled 16 fun to => do
    finished (← C.getrlimit what to)
    return 16
  let limit := numberIn bytes 0 8
  -- the greatest number is no limit, with or without the sign's bit
  return if limit ≥ 0x7fffffffffffffff then 0 else limit

@[export lean_uv_get_constrained_memory]
def limitBytes : IO UInt64 := do
  let dataSize := 2
  let (addressSpace, group) ← match ← system with
    | .macArm => pure (5, 0)
    | .linuxArm | .linuxX86 => do pure (9, ((← memoryGroup?).map (·.limit)).getD 0)
  return smallerLimit group (smallerLimit (← limitOf addressSpace) (← limitOf dataSize))

@[export lean_uv_get_available_memory]
def availableBytes : IO UInt64 := do
  match ← system with
  | .macArm => bytesOfPages [.free, .inactive, .purgeable]
  | .linuxArm | .linuxX86 =>
    let some group := ← memoryGroup? | return 0
    let limit := group.limit
    if limit == 0 || limit > (← memoryInAll) then memoryFree
    else return if limit < group.used then 0 else limit - group.used

end Uv
end Runtime
