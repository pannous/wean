import wean.Runtime.Uv.Socket

/-! Connections after lean/src/runtime/uv/tcp.cpp and what it uses of libuv (src/unix/tcp.c and stream.c there). -/

namespace Runtime.Uv
open Backend.Layout Std.Net

structure Tcp where
  socket : Socket
  accepting : Slot
  /-- What waits for a client before the socket listens. -/
  onListen : IO.Ref (BaseIO Unit)
  listens : IO.Ref Bool
  isConnecting : IO.Ref Bool
  canRead : IO.Ref Bool
  canWrite : IO.Ref Bool
  isShuttingDown : IO.Ref Bool
  /-- That an address is in use is said by what uses it next. -/
  lateFault : IO.Ref (Option IO.Error)
deriving Nonempty

namespace Tcp

@[export lean_uv_tcp_new]
def new : IO Tcp := return {
  socket := ← Socket.new streamKind, accepting := ← IO.mkRef none, onListen := ← IO.mkRef (pure ())
  listens := ← IO.mkRef false, isConnecting := ← IO.mkRef false, canRead := ← IO.mkRef false
  canWrite := ← IO.mkRef false, isShuttingDown := ← IO.mkRef false, lateFault := ← IO.mkRef none }

def noParallelAccept : String :=
  "parallel accept is not allowed! consider binding multiple sockets to the same address and accepting on them instead"

@[export lean_uv_tcp_connect]
def connect (tcp address : Address) : IO (IO.Promise (Except IO.Error Unit)) := do
  let (tcp, address) : Tcp × SocketAddress := (← borrowed tcp, ← borrowed address)
  let socket := tcp.socket
  if ← tcp.isConnecting.get then Fault.alreadyBegun.throw
  let promise ← IO.Promise.new
  if let some fault := ← tcp.lateFault.swap none then
    promise.resolve (.error fault)
    return promise
  discard <| socket.openFor (familyOf address)
  if failed (← onBytes (bytesOfAddress (← netNumbers) address) (C.connect (← socket.numberWide))) then
    if ← Fault.refused.isLast then
      promise.resolve (.error (← Fault.refused.error))
      return promise
    unless ← Fault.inProgress.isLast do throwLastError
  tcp.canRead.set true
  tcp.canWrite.set true
  tcp.isConnecting.set true
  socket.isHeld.set true
  socket.whenReady socket.writing .writing socket.connected? fun result => do
    tcp.isConnecting.set false
    socket.isHeld.set false
    promise.resolve result
    if result matches .error _ then
      tcp.canRead.set false
      tcp.canWrite.set false
      socket.cancelJobs
    else socket.work
  return promise

/-- Several pieces go as one. -/
@[export lean_uv_tcp_send]
def send (tcp : Address) (pieces : Array ByteArray) : IO (IO.Promise (Except IO.Error Unit)) := do
  let tcp : Tcp ← borrowed tcp
  if pieces.isEmpty then
    let promise ← IO.Promise.new
    promise.resolve (.ok ())
    return promise
  if (← tcp.socket.file.get).isNone then throw (← errorOf badFile)
  unless ← tcp.canWrite.get do Fault.brokenPipe.throw
  tcp.socket.write (writeFrom tcp.socket (Socket.joined pieces) (← IO.mkRef 0))
where
  /-- The error of a number that is no file's (`EBADF`). -/
  badFile : UInt32 := 9
  writeFrom (socket : Socket) (bytes : ByteArray) (done : IO.Ref Address) : IO (Option Unit) := do
    repeat
      let start ← done.get
      if start.toNat ≥ bytes.size then break
      let some count ← unlessWaits (← onBytes bytes fun place size => do
          C.sendto (← socket.numberWide) (place + start) (size - start.toUInt64) 0 0 0) | return none
      done.set (start + count.toAddress)
    return some ()

def reading [Nonempty α] (tcp : Tcp) (step : IO (Option α)) : IO (IO.Promise (Except IO.Error α)) := do
  if ← tcp.socket.reading.isBusy then Fault.alreadyBegun.throw
  unless ← tcp.canRead.get do Fault.notConnected.throw
  tcp.socket.read do if ← tcp.isConnecting.get then return none else step

@[export lean_uv_tcp_recv]
def receive (tcp : Address) (size : UInt64) : IO (IO.Promise (Except IO.Error (Option ByteArray))) := do
  let tcp : Tcp ← borrowed tcp
  tcp.reading do
    let some bytes ← Socket.receive size fun place => do
      unlessWaits (← C.recvfrom (← tcp.socket.numberWide) place size 0 0 0) | return none
    return some (if bytes.isEmpty then none else some bytes)

/-- Says only that there is something, be it the end. -/
@[export lean_uv_tcp_wait_readable]
def waitReadable (tcp : Address) : IO (IO.Promise (Except IO.Error Bool)) := do
  let tcp : Tcp ← borrowed tcp
  tcp.reading do return some true

@[export lean_uv_tcp_cancel_recv]
def cancelReceive (tcp : Address) : IO Unit := do (← borrowed (α := Tcp) tcp).socket.reading.stop

@[export lean_uv_tcp_bind]
def bind (tcp address : Address) : IO Unit := do
  let (tcp, address) : Tcp × SocketAddress := (← borrowed tcp, ← borrowed address)
  try tcp.socket.bind address (·.reusesAddress)
  catch error =>
    unless ← Fault.addressInUse.isLast do throw error
    tcp.lateFault.set (some error)

@[export lean_uv_tcp_listen]
def listen (tcp : Address) (most : UInt32) : IO Unit := do
  let tcp : Tcp ← borrowed tcp
  if let some fault := ← tcp.lateFault.get then throw fault
  discard <| tcp.socket.openFor .ipv4
  finished (← C.listen (← tcp.socket.numberWide) most.toUInt64)
  tcp.listens.set true
  (← tcp.onListen.swap (pure ()))

/-- A client that waits; none if there is none. -/
def client? (tcp : Tcp) : IO (Option Tcp) := do
  unless ← tcp.listens.get do return none
  let some number ← unlessWaits (wide (← C.accept (← tcp.socket.numberWide) 0 0)) | return none
  let client ← Tcp.new
  client.socket.adopt number.toUInt32 (← tcp.socket.family.get)
  client.canRead.set true
  client.canWrite.set true
  return some client

@[export lean_uv_tcp_accept]
def accept (tcp : Address) : IO (IO.Promise (Except IO.Error Tcp)) := do
  let tcp : Tcp ← borrowed tcp
  if ← tcp.accepting.isBusy then Fault.alreadyBegun.throw noParallelAccept
  let promise ← IO.Promise.new
  match ← tcp.client?.toBaseIO with
  | .ok (some client) => promise.resolve (.ok client)
  | .error error => promise.resolve (.error error)
  | .ok none =>
    let wait := tcp.socket.whenReady tcp.accepting .reading tcp.client? promise.resolve
    if ← tcp.listens.get then wait else
      tcp.accepting.set (some (← watch noFile 0 forever (pure ())))
      tcp.onListen.set do
        tcp.accepting.stop
        wait
  return promise

@[export lean_uv_tcp_try_accept]
def tryAccept (tcp : Address) : IO (Except IO.Error (Option Tcp)) := do
  let tcp : Tcp ← borrowed tcp
  if ← tcp.accepting.isBusy then Fault.alreadyBegun.throw noParallelAccept
  return .ok (← tcp.client?)

@[export lean_uv_tcp_cancel_accept]
def cancelAccept (tcp : Address) : IO Unit := do
  let tcp : Tcp ← borrowed tcp
  tcp.onListen.set (pure ())
  tcp.accepting.stop

/-- Ends the writing side, after all that is still to be written. -/
@[export lean_uv_tcp_shutdown]
def shutdown (tcp : Address) : IO (IO.Promise (Except IO.Error Unit)) := do
  let tcp : Tcp ← borrowed tcp
  if ← tcp.isShuttingDown.get then Fault.alreadyBegun.throw "shutdown already in progress"
  unless ← tcp.canWrite.get do Fault.notConnected.throw
  tcp.canWrite.set false
  tcp.isShuttingDown.set true
  tcp.socket.write do
    tcp.isShuttingDown.set false
    finished (← C.shutdown (← tcp.socket.numberWide) writingSide)
    return some ()

@[export lean_uv_tcp_getpeername]
def otherAddress (tcp : Address) : IO SocketAddress := do
  let tcp : Tcp ← borrowed tcp
  if let some fault := ← tcp.lateFault.get then throw fault
  tcp.socket.otherAddress

@[export lean_uv_tcp_getsockname]
def ownAddress (tcp : Address) : IO SocketAddress := do
  let tcp : Tcp ← borrowed tcp
  if let some fault := ← tcp.lateFault.get then throw fault
  tcp.socket.ownAddress

@[export lean_uv_tcp_nodelay]
def sendAtOnce (tcp : Address) : IO Unit := do
  (← borrowed (α := Tcp) tcp).socket.setWhenOpen (·.setNumber noDelay 1)

def aliveEvery : UInt32 := 1
def aliveTries : UInt32 := 10

/-- Asks whether the other side is there after so many seconds of silence. -/
@[export lean_uv_tcp_keepalive]
def keepAlive (tcp : Address) (enable : Int8) (seconds : UInt32) : IO Unit := do
  let on := enable != 0
  if on && seconds == 0 then Fault.invalid.throw
  (← borrowed (α := Tcp) tcp).socket.setWhenOpen fun socket => do
    socket.setNumber (← Socket.general (·.staysAlive)) (if on then 1 else 0)
    if on then
      let numbers ← netNumbers
      socket.setNumber ⟨tcpLevel, numbers.aliveAfter⟩ seconds
      socket.setNumber ⟨tcpLevel, numbers.aliveEvery⟩ aliveEvery
      socket.setNumber ⟨tcpLevel, numbers.aliveTries⟩ aliveTries

end Tcp
end Runtime.Uv
