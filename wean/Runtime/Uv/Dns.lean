import Runtime.Uv.Net

/-!
Names of the net after lean/src/runtime/uv/dns.cpp. The functions of C wait for the answer, and nothing else goes on
until then.
-/

namespace Runtime
namespace C
@[extern wasm "c.getaddrinfo"] opaque getaddrinfo (name service wanted to : Address) : BaseIO Address
@[extern wasm "c.freeaddrinfo"] opaque freeaddrinfo (first : Wide) : BaseIO Unit
@[extern wasm "c.getnameinfo"]
opaque getnameinfo (address : Address) (size : Wide) (name : Address) (nameRoom : Wide) (service : Address)
  (serviceRoom how : Wide) : BaseIO Address
end C

namespace Uv
open Backend.Layout Std.Net

/-! ## Why a name has no answer -/

/-- An error of `getaddrinfo`: its number in libuv and in the systems, and what libuv says. -/
structure NameFault where
  number : UInt32
  onLinux : Int
  onMac : Int
  details : String

def nameFaults : List NameFault := [
  ⟨3000, -9, 1, "address family not supported"⟩, ⟨3001, -3, 2, "temporary failure"⟩, ⟨3002, -1, 3, "bad ai_flags value"⟩,
  ⟨3004, -4, 4, "permanent failure"⟩, ⟨3005, -6, 5, "ai_family not supported"⟩, ⟨3006, -10, 6, "out of memory"⟩,
  ⟨3007, -5, 7, "no address"⟩, ⟨3008, -2, 8, "unknown node or service"⟩, ⟨3009, -12, 14, "argument buffer overflow"⟩,
  ⟨3010, -8, 9, "service not available for socket type"⟩, ⟨3011, -7, 10, "socket type not supported"⟩,
  ⟨3013, 0, 12, "invalid value for hints"⟩, ⟨3014, 0, 13, "resolved protocol is unknown"⟩]

/-- The end of a function that gives such an error, or zero. The system's own error stands for the one of 11. -/
def answered (result : Address) : IO Unit := do
  let code := result.toUInt32.toInt32.toInt
  if code == 0 then return
  let isIt ← match ← system with
    | .macArm => pure fun (fault : NameFault) => fault.onMac == code
    | .linuxArm | .linuxX86 => pure fun (fault : NameFault) => fault.onLinux == code
  match nameFaults.find? isIt with
    | some fault => throw (.otherError fault.number fault.details)
    | none => throwLastError

/-! ## Asking -/

/-- Where the parts of C's `addrinfo` stand. The address and the name of its owner change places between the systems. -/
def infoBytes : Address := 48
def infoFamilyAt : Address := 4
def infoSizeAt : Address := 16
def infoAddressAt : BaseIO Address := return match ← system with
  | .macArm => 32
  | .linuxArm | .linuxX86 => 24
def infoNextAt : Address := 40

/-- Bytes of C's memory. -/
def bytesOfC (place : Wide) (size : Address) : IO ByteArray := filled size fun to => do
  discard <| C.memcpy to place size.toUInt64
  return size

def ipOf : SocketAddress → IPAddr
  | .v4 { addr, .. } => .v4 addr
  | .v6 { addr, .. } => .v6 addr

partial def addressesFrom (info : Wide) (known : Array IPAddr) : IO (Array IPAddr) := do
  if info == 0 then return known
  let size := (← bytesOfC (info + infoSizeAt.toUInt64) 4).data.foldr (fun byte size => size * 256 + byte.toNat) 0
  let address ← bytesOfC (← pointerAt (info + (← infoAddressAt).toUInt64)) size.toUSize
  let known := match addressFrom? (← netNumbers) address with
    | some address => known.push (ipOf address)
    | none => known
  addressesFrom (← pointerAt (info + infoNextAt.toUInt64)) known

def isPlain (text : String) : Bool :=
  text.all fun (char : Char) => char.isAlphanum || "-_.:/+~@=,%".contains char

/-- What an action gives, as the promise of it. -/
def promised [Nonempty α] (act : IO α) : IO (IO.Promise (Except IO.Error α)) := do
  let promise ← IO.Promise.new
  promise.resolve (← act.toBaseIO)
  return promise

/-- The addresses of a name: of any family, or of one alone for 1 and 2. -/
@[export lean_uv_dns_get_info]
def addressesOf (name service : Address) (family : UInt8) : IO (IO.Promise (Except IO.Error (Array IPAddr))) := do
  let (name, service) : String × String := (← borrowed name, ← borrowed service)
  let invalid := 22
  unless isPlain name do throw (.invalidArgument none invalid "name is not ASCII")
  unless isPlain service do throw (.invalidArgument none invalid "service is not ASCII")
  let numbers ← netNumbers
  let code := match family with
    | 1 => (AddressFamily.code numbers .ipv4).toUInt8
    | 2 => (AddressFamily.code numbers .ipv6).toUInt8
    | _ => 0
  let wanted := (zeros infoBytes.toNat).set! infoFamilyAt.toNat code
  promised do
    let result ← placed name fun name => placed service fun service => onBytes wanted fun wanted _ =>
      C.getaddrinfo (textBytes name) (textBytes service) wanted rowAt
    answered result
    let first ← load64 rowAt
    try addressesFrom first #[]
    finally C.freeaddrinfo first

/-- As libuv leaves room for them (`NI_MAXHOST`, `NI_MAXSERV`). -/
def nameRoom : Address := 1025
def serviceRoom : Address := 32

@[export lean_uv_dns_get_name]
def nameOf (address : Address) : IO (IO.Promise (Except IO.Error (String × String))) := do
  let address ← borrowed address
  let address := bytesOfAddress (← netNumbers) address
  promised do
    let service ← IO.mkRef ""
    let name ← textWritten none fun namePlace => do
      service.set <| ← textWritten none fun servicePlace => do
        answered (← onBytes address fun place size =>
          C.getnameinfo place size namePlace nameRoom.toUInt64 servicePlace serviceRoom.toUInt64 0)
        return 1
      return 1
    return (name, ← service.get)

end Uv
end Runtime
