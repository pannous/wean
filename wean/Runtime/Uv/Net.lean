import Runtime.File
import Std.Net.Addr

/-!
Addresses of the net as the system takes them, and what it is asked about sockets: lean/src/runtime/uv/net_addr.cpp and
the numbers that libuv takes from C's headers.
-/

namespace Runtime

namespace C
@[extern wasm "c.socket"] opaque socket (family kind protocol : Wide) : BaseIO Address
@[extern wasm "c.connect"] opaque connect (socket : Wide) (address : Address) (size : Wide) : BaseIO Address
@[extern wasm "c.bind"] opaque bind (socket : Wide) (address : Address) (size : Wide) : BaseIO Address
@[extern wasm "c.listen"] opaque listen (socket most : Wide) : BaseIO Address
@[extern wasm "c.accept"] opaque accept (socket : Wide) (address size : Address) : BaseIO Address
@[extern wasm "c.shutdown"] opaque shutdown (socket how : Wide) : BaseIO Address
@[extern wasm "c.getsockname"] opaque getsockname (socket : Wide) (address size : Address) : BaseIO Address
@[extern wasm "c.getpeername"] opaque getpeername (socket : Wide) (address size : Address) : BaseIO Address
@[extern wasm "c.getsockopt"] opaque getsockopt (socket level name : Wide) (value size : Address) : BaseIO Address
@[extern wasm "c.setsockopt"] opaque setsockopt (socket level name : Wide) (value : Address) (size : Wide) : BaseIO Address
@[extern wasm "c.sendto"]
opaque sendto (socket : Wide) (bytes : Address) (count how : Wide) (address : Address) (size : Wide) : BaseIO Wide
@[extern wasm "c.recvfrom"]
opaque recvfrom (socket : Wide) (to : Address) (count how : Wide) (address size : Address) : BaseIO Wide
@[extern wasm "c.inet_ntop"] opaque inetNtop (family : Wide) (address to : Address) (room : Wide) : BaseIO Wide
@[extern wasm "c.inet_pton"] opaque inetPton (family : Wide) (text to : Address) : BaseIO Address
end C

namespace Uv
open Backend.Layout Std.Net

/-! ## Numbers -/

/-- What can be set of a socket: where it belongs and its number there. -/
structure Setting where
  level : Wide
  name : Wide

/-- A setting that goes by another name for each family of addresses. -/
structure FamilySetting where
  v4 : Wide
  v6 : Wide

@[inline] def streamKind : Wide := 1
@[inline] def datagramKind : Wide := 2
@[inline] def writingSide : Wide := 1
@[inline] def ipLevel : Wide := 0
@[inline] def tcpLevel : Wide := 6
@[inline] def ip6Level : Wide := 41
@[inline] def noDelay : Setting := ⟨tcpLevel, 1⟩

structure NetNumbers where
  family6 : Wide
  /-- Whether an address begins with its size. -/
  statesSize : Bool
  socketLevel : Wide
  reusesAddress : Wide
  /-- What lets several sockets for datagrams have one address. -/
  sharesAddress : Wide
  broadcasts : Wide
  pendingError : Wide
  staysAlive : Wide
  /-- What keeps a write to a closed connection from a signal, where a socket can be told that. -/
  neverSignals : Option Wide
  aliveAfter : Wide
  aliveEvery : Wide
  aliveTries : Wide
  hops : FamilySetting
  castInterface : FamilySetting
  castHops : FamilySetting
  castLoop : FamilySetting
  joins : FamilySetting
  leaves : FamilySetting

def macNet : NetNumbers := {
  family6 := 30, statesSize := true, socketLevel := 0xffff, reusesAddress := 0x4, sharesAddress := 0x200
  broadcasts := 0x20, pendingError := 0x1007, staysAlive := 0x8, neverSignals := some 0x1022
  aliveAfter := 0x10, aliveEvery := 0x101, aliveTries := 0x102
  hops := ⟨4, 4⟩, castInterface := ⟨9, 9⟩, castHops := ⟨10, 10⟩, castLoop := ⟨11, 11⟩, joins := ⟨12, 12⟩, leaves := ⟨13, 13⟩ }
def linuxNet : NetNumbers := {
  family6 := 10, statesSize := false, socketLevel := 1, reusesAddress := 2, sharesAddress := 2
  broadcasts := 6, pendingError := 4, staysAlive := 9, neverSignals := none
  aliveAfter := 4, aliveEvery := 5, aliveTries := 6
  hops := ⟨2, 16⟩, castInterface := ⟨32, 17⟩, castHops := ⟨33, 18⟩, castLoop := ⟨34, 19⟩, joins := ⟨35, 20⟩, leaves := ⟨36, 21⟩ }

def netNumbers : BaseIO NetNumbers := return match ← system with
  | .macArm => macNet
  | .linuxArm | .linuxX86 => linuxNet

/-- The errors that libuv finds itself, or takes otherwise than as they come. -/
inductive Fault where
  | addressInUse | wrongFamily | alreadyBegun | notConnected | isConnected | inProgress | refused | brokenPipe | canceled
  | needsAddress | noBuffer | invalid

def Fault.number (fault : Fault) : BaseIO UInt32 := do
  let (onLinux, onMac) : UInt32 × UInt32 := match fault with
    | .addressInUse => (98, 48)
    | .wrongFamily => (97, 47)
    | .alreadyBegun => (114, 37)
    | .notConnected => (107, 57)
    | .isConnected => (106, 56)
    | .inProgress => (115, 36)
    | .refused => (111, 61)
    | .brokenPipe => (32, 32)
    | .canceled => (125, 89)
    | .needsAddress => (89, 39)
    | .noBuffer => (105, 55)
    | .invalid => (22, 22)
  return match ← system with
    | .macArm => onMac
    | .linuxArm | .linuxX86 => onLinux

def Fault.error (fault : Fault) (about : Option String := none) : BaseIO IO.Error := do errorOf (← fault.number) about
def Fault.throw (fault : Fault) (about : Option String := none) : IO α := do throwThe IO.Error (← fault.error about)
/-- Whether the last function failed for this. -/
def Fault.isLast (fault : Fault) : BaseIO Bool := return (← lastError) == (← fault.number)

/-! ## Addresses -/

def AddressFamily.code (numbers : NetNumbers) : AddressFamily → Wide
  | .ipv4 => 2
  | .ipv6 => numbers.family6

def bytesOf16 (number : UInt16) : List UInt8 := [(number >>> 8).toUInt8, number.toUInt8]
def number16 (high low : UInt8) : UInt16 := high.toUInt16 <<< 8 ||| low.toUInt16

/-- As the net has them: the first byte first. -/
def bytesOfIP : IPAddr → ByteArray
  | .v4 address => ⟨address.octets.toArray⟩
  | .v6 address => ⟨address.segments.toArray.flatMap fun segment => (bytesOf16 segment).toArray⟩

def ipv4From (bytes : ByteArray) (start : Nat) : IPv4Addr := { octets := .ofFn fun i => bytes.get! (start + i) }
def ipv6From (bytes : ByteArray) (start : Nat) : IPv6Addr :=
  { segments := .ofFn fun i => number16 (bytes.get! (start + 2 * i)) (bytes.get! (start + 2 * i + 1)) }

/-- The size, the family and the port. -/
def beginning (numbers : NetNumbers) (family : AddressFamily) (port : UInt16) (size : UInt8) : ByteArray :=
  let code := (AddressFamily.code numbers family).toUInt8
  ⟨((if numbers.statesSize then [size, code] else [code, 0]) ++ bytesOf16 port).toArray⟩

def zeros (count : Nat) : ByteArray := ⟨.replicate count 0⟩

/-- C's `sockaddr_in` or `sockaddr_in6`. -/
def bytesOfAddress (numbers : NetNumbers) : SocketAddress → ByteArray
  | .v4 { addr, port } => beginning numbers .ipv4 port 16 ++ bytesOfIP (.v4 addr) ++ zeros 8
  | .v6 { addr, port } => beginning numbers .ipv6 port 28 ++ zeros 4 ++ bytesOfIP (.v6 addr) ++ zeros 4

/-- The longest address, as libuv leaves room for it (`sockaddr_storage`). -/
def addressRoom : Address := 128

/-- None if it is of another family. -/
def addressFrom? (numbers : NetNumbers) (bytes : ByteArray) : Option SocketAddress :=
  let port := number16 (bytes.get! 2) (bytes.get! 3)
  let family := (if numbers.statesSize then bytes.get! 1 else bytes.get! 0).toUInt64
  if bytes.size < 16 then none
  else if family == AddressFamily.code numbers .ipv4 then some (.v4 { addr := ipv4From bytes 4, port })
  else if family == AddressFamily.code numbers .ipv6 && bytes.size ≥ 28 then some (.v6 { addr := ipv6From bytes 8, port })
  else none

def familyOf : SocketAddress → AddressFamily
  | .v4 _ => .ipv4
  | .v6 _ => .ipv6
def familyOfIP : IPAddr → AddressFamily
  | .v4 _ => .ipv4
  | .v6 _ => .ipv6

/-- The place of bytes for a function of C, as long as that runs. -/
@[inline] def onBytes (bytes : ByteArray) (call : Address → Wide → BaseIO β) : BaseIO β :=
  placed bytes fun bytes => do call (arrayValues bytes) (← arraySize bytes).toUInt64

/-- An address that a function of C writes with its size; the size stands at `rowAt`. -/
def addressGiven (call : Address → Address → BaseIO Address) : IO SocketAddress := do
  let bytes ← filled addressRoom fun place => do
    store rowAt addressRoom
    finished (← call place rowAt)
    load rowAt
  match addressFrom? (← netNumbers) bytes with
  | some address => return address
  | none => Fault.wrongFamily.throw

/-! ## Addresses as texts -/

def textOfIP (ip : IPAddr) : BaseIO String := do
  let family := AddressFamily.code (← netNumbers) (familyOfIP ip)
  let written ← (textWritten none fun place => onBytes (bytesOfIP ip) fun bytes _ =>
    C.inetNtop family bytes place pathRoom.toUInt64).toBaseIO
  return written.toOption.getD ""

/-- A number of an address with dots, which has no zero in front. -/
def octet? (text : String) : Option UInt8 := do
  guard (text == "0" || !text.startsWith "0")
  let number ← text.toNat?
  if number < 256 && text.all Char.isDigit then some number.toUInt8 else none

def ipv4? (text : String) : Option IPv4Addr := do
  let [a, b, c, d] ← ((text.splitOn ".").mapM octet?) | none
  return .ofParts a b c d

/-- What stands after a `%` names the interface, which an address here does not have. -/
def ipv6? (text : String) : BaseIO (Option IPv6Addr) := do
  let address := (text.takeWhile (· != '%')).toString
  let last := (address.splitOn ":").getLast?.getD ""
  if text.contains '\x00' || (last.contains '.' && (ipv4? last).isNone) then return none
  let read ← (filled 16 fun place => do
    let family := AddressFamily.code (← netNumbers) .ipv6
    if (← placed address fun address => C.inetPton family (textBytes address) place) != 1 then throwLastError
    return 16).toBaseIO
  return read.toOption.map (ipv6From · 0)

@[export lean_uv_ntop_v4]
unsafe def textOfIPv4 (address : Address) : String :=
  unsafeBaseIO do textOfIP (.v4 (← borrowed address))
@[export lean_uv_ntop_v6]
unsafe def textOfIPv6 (address : Address) : String :=
  unsafeBaseIO do textOfIP (.v6 (← borrowed address))
@[export lean_uv_pton_v4]
unsafe def ipv4OfText (text : Address) : Option IPv4Addr := unsafeBaseIO do return ipv4? (← borrowed text)
@[export lean_uv_pton_v6]
unsafe def ipv6OfText (text : Address) : Option IPv6Addr := unsafeBaseIO do ipv6? (← borrowed text)

end Uv
end Runtime
