import Std.Internal.UV.System
import Std.Internal.UV.Signal
import Std.Net.Addr
open Std.Internal.UV Std.Internal.UV.System

/-- What an action gives, or its error. -/
def tell [Repr α] (name : String) (act : IO α) : IO Unit := do
  IO.println s!"{name}: {← (return (repr (← act)).pretty) <|> pure "?"}"
def tellError (name : String) (act : IO Unit) : IO Unit := do
  try act; IO.println s!"{name}: done" catch error => IO.println s!"{name}: {error}"
/-- Whether two numbers are as near as two runs can be. -/
def near (a b : UInt64) : Bool := a ≤ 2 * b && b ≤ 2 * a

def signalled (number : Int32) (repeating : Bool) (name : String) : IO Unit := do
  let send : IO Unit := do discard <| IO.Process.run { cmd := "kill", args := #[s!"-{name}", toString (← osGetPid)] }
  let one ← Signal.mk number repeating
  let other ← Signal.mk number false
  let first ← one.next
  let second ← other.next
  send
  IO.println s!"{name}: {(← IO.wait first.result?)} {(← IO.wait second.result?)}"
  if repeating then
    let again ← one.next
    send
    IO.println s!"{name} again: {(← IO.wait again.result?)}"
  one.stop

def main (arguments : List String) : IO Unit := do
  IO.println s!"{arguments}"
  tell "user" osGetPasswd
  tell "group" (osGetGroup 20)
  tell "no group" (osGetGroup 240000)
  tell "names" osUname
  tell "host" osGetHostname
  tell "home" osHomedir
  tell "for a while" osTmpdir
  tell "folder" cwd
  tell "memory" totalMemory
  tell "limit" constrainedMemory
  IO.println s!"up {near (← uptime) (← uptime)} free {decide ((← freeMemory) > 0)} {decide ((← availableMemory) ≥ (← freeMemory))}"
  let processors ← cpuInfo
  IO.println s!"{processors.size} {processors.map fun one => (one.model, one.speed, decide (one.times.user > 0), decide (one.times.idle > 0))}"
  let used ← getrusage
  IO.println s!"used {decide (used.maxRSS > 1000)} {decide (used.maxRSS < 10000000)} {used.ixRSS} {decide (used.minFlt > 0)}"
  tellError "set" (osSetenv "WEAN" "a=b")
  tell "get" (osGetenv "WEAN")
  IO.println s!"{(← osEnviron).find? (·.1 == "WEAN")} {decide ((← osEnviron).size > 1)}"
  tellError "unset" (osUnsetenv "WEAN")
  tell "get" (osGetenv "WEAN")
  tellError "bad name" (osSetenv "a=b" "c")
  tellError "bad byte" (osSetenv "a\x00" "c")
  tellError "bad folder" (chdir "/nowhere")
  tellError "too low" (osSetPriority 0 20)
  tellError "priority" (osSetPriority 0 3)
  tell "priority" (osGetPriority 0)
  tell "of nobody" (osGetPriority 99999999)
  let bytes ← IO.wait (← random 40).result?
  IO.println s!"{bytes.map fun | .ok bytes => bytes.size | .error _ => 0}"
  tellError "too much chance" do discard <| random 0x80000000
  setProcessTitle "a title"
  tell "title" getProcessTitle
  let seen ← IO.Process.run { cmd := "ps", args := #["-o", "args=", "-p", toString (← osGetPid)] }
  IO.println s!"seen {seen.trimAsciiEnd.endsWith "a title"}"
  for interface in ← Std.Net.interfaceAddresses do
    let octets := interface.physicalAddress.octets.toArray
    IO.println s!"{interface.name} {octets} {interface.isLoopback} {interface.address} {interface.netMask}"
  signalled 10 true "USR1"
  signalled 17 false "CHLD"
  signalled 1 false "HUP"
  signalled 28 true "WINCH"
  tellError "no signal" do discard <| (← Signal.mk 9 false).next
  -- another program has the signals as they were
  let waiting ← Signal.mk 15 false
  discard <| waiting.next
  let child ← IO.Process.spawn { cmd := "sleep", args := #["20"] }
  discard <| IO.Process.run { cmd := "kill", args := #[toString child.pid] }
  IO.println s!"child {← child.wait}"
  waiting.stop
