import wean.Runtime.Uv.Socket

/-! Datagrams after lean/src/runtime/uv/udp.cpp and what it uses of libuv (src/unix/udp.c there). -/

namespace Runtime.Uv
open Backend.Layout Std.Net

structure Udp where
  socket : Socket
  isConnected : IO.Ref Bool
deriving Nonempty

namespace Udp

@[export lean_uv_udp_new]
def new : IO Udp := return { socket := ← Socket.new datagramKind, isConnected := ← IO.mkRef false }

def anyAddress : AddressFamily → SocketAddress
  | .ipv4 => .v4 { addr := .ofParts 0 0 0 0, port := 0 }
  | .ipv6 => .v6 { addr := .ofParts 0 0 0 0 0 0 0 0, port := 0 }

/-- Who sends or waits for something has an address of its own. -/
def bindIfFree (udp : Udp) (family : AddressFamily) : IO Unit := do
  if (← udp.socket.file.get).isNone then udp.socket.bind (anyAddress family) (·.sharesAddress)

@[export lean_uv_udp_bind]
def bind (udp address : Address) : IO Unit := do
  (← borrowed (α := Udp) udp).socket.bind (← borrowed address) (·.sharesAddress)

@[export lean_uv_udp_connect]
def connect (udp address : Address) : IO Unit := do
  let (udp, address) : Udp × SocketAddress := (← borrowed udp, ← borrowed address)
  if ← udp.isConnected.get then Fault.isConnected.throw
  udp.bindIfFree (familyOf address)
  finished (← onBytes (bytesOfAddress (← netNumbers) address) (C.connect (← udp.socket.numberWide)))
  udp.isConnected.set true

/-- Several pieces are one datagram. -/
@[export lean_uv_udp_send]
def send (udp : Address) (pieces : Array ByteArray) (address : Address) : IO (IO.Promise (Except IO.Error Unit)) := do
  let (udp, address) : Udp × Option SocketAddress := (← borrowed udp, ← borrowed address)
  if pieces.isEmpty then
    let promise ← IO.Promise.new
    promise.resolve (.ok ())
    return promise
  match address, ← udp.isConnected.get with
    | none, false => Fault.needsAddress.throw
    | some _, true => Fault.isConnected.throw
    | _, _ => pure ()
  if let some address := address then udp.bindIfFree (familyOf address)
  let bytes := Socket.joined pieces
  let target := address.map (bytesOfAddress (← netNumbers))
  udp.socket.write do
    let sent ← onBytes bytes fun place size => do
      let number ← udp.socket.numberWide
      match target with
        | none => C.sendto number place size 0 0 0
        | some target => onBytes target fun target targetSize => C.sendto number place size 0 target targetSize
    return (← unlessWaits sent).map fun _ => ()

def reading [Nonempty α] (udp : Udp) (step : IO (Option α)) : IO (IO.Promise (Except IO.Error α)) := do
  if ← udp.socket.reading.isBusy then Fault.alreadyBegun.throw
  udp.bindIfFree .ipv4
  udp.socket.read step

/-- One datagram, cut to the size, with where it comes from. -/
@[export lean_uv_udp_recv]
def receive (udp : Address) (size : UInt64) : IO (IO.Promise (Except IO.Error (ByteArray × Option SocketAddress))) := do
  let udp : Udp ← borrowed udp
  udp.reading do
    let sender ← IO.mkRef ByteArray.empty
    let some bytes ← Socket.receive size fun place => do
      let count ← IO.mkRef none
      sender.set <| ← filled addressRoom fun senderPlace => do
        store rowAt addressRoom
        count.set (← unlessWaits (← C.recvfrom (← udp.socket.numberWide) place size 0 senderPlace rowAt))
        load rowAt
      count.get | return none
    return some (bytes, addressFrom? (← netNumbers) (← sender.get))

@[export lean_uv_udp_wait_readable]
def waitReadable (udp : Address) : IO (IO.Promise (Except IO.Error Unit)) := do
  let udp : Udp ← borrowed udp
  udp.reading do return some ()

@[export lean_uv_udp_cancel_recv]
def cancelReceive (udp : Address) : IO Unit := do (← borrowed (α := Udp) udp).socket.reading.stop

@[export lean_uv_udp_getpeername]
def otherAddress (udp : Address) : IO SocketAddress := do (← borrowed (α := Udp) udp).socket.otherAddress
@[export lean_uv_udp_getsockname]
def ownAddress (udp : Address) : IO SocketAddress := do (← borrowed (α := Udp) udp).socket.ownAddress

/-! ## Settings -/

@[export lean_uv_udp_set_broadcast]
def setBroadcast (udp : Address) (on : Bool) : IO Unit := do
  (← borrowed (α := Udp) udp).socket.setNumber (← Socket.general (·.broadcasts)) (if on then 1 else 0)

def setOfFamily (udp : Address) (name : NetNumbers → FamilySetting) (value : UInt32) : IO Unit := do
  let socket := (← borrowed (α := Udp) udp).socket
  socket.setNumber (← socket.ofFamily name) value

def mostHops : UInt32 := 255

@[export lean_uv_udp_set_multicast_loop]
def setCastLoop (udp : Address) (on : Bool) : IO Unit := setOfFamily udp (·.castLoop) (if on then 1 else 0)
@[export lean_uv_udp_set_multicast_ttl]
def setCastHops (udp : Address) (most : UInt32) : IO Unit := do
  if most > mostHops then Fault.invalid.throw
  setOfFamily udp (·.castHops) most
@[export lean_uv_udp_set_ttl]
def setHops (udp : Address) (most : UInt32) : IO Unit := do
  if most == 0 || most > mostHops then Fault.invalid.throw
  setOfFamily udp (·.hops) most

/-- The interface of a group is named by its address, which a number stands for with the longer addresses: zero is any. -/
def anyInterface : ByteArray := zeros 4

/-- Leaves a group of receivers, or joins it. -/
@[export lean_uv_udp_set_membership]
def setMembership (udp group interface : Address) (joins : UInt8) : IO Unit := do
  let (udp, group, interface) : Udp × IPAddr × Option IPAddr := (← borrowed udp, ← borrowed group, ← borrowed interface)
  udp.bindIfFree (familyOfIP group)
  let numbers ← netNumbers
  let names := if joins == 0 then numbers.leaves else numbers.joins
  match group, interface with
    | .v4 _, some (.v4 interface) => udp.socket.set ⟨ipLevel, names.v4⟩ (bytesOfIP group ++ bytesOfIP (.v4 interface))
    | .v4 _, none => udp.socket.set ⟨ipLevel, names.v4⟩ (bytesOfIP group ++ anyInterface)
    | .v4 _, some (.v6 _) | .v6 _, some (.v4 _) => Fault.invalid.throw
    | .v6 _, _ => udp.socket.set ⟨ip6Level, names.v6⟩ (bytesOfIP group ++ anyInterface)

@[export lean_uv_udp_set_multicast_interface]
def setCastInterface (udp interface : Address) : IO Unit := do
  let (udp, interface) : Udp × IPAddr := (← borrowed udp, ← borrowed interface)
  let names := (← netNumbers).castInterface
  match interface with
    | .v4 _ => udp.socket.set ⟨ipLevel, names.v4⟩ (bytesOfIP interface)
    | .v6 _ => udp.socket.set ⟨ip6Level, names.v6⟩ anyInterface

end Udp
end Runtime.Uv
