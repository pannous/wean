import Std.Async
/-! What a task made by `bind` holds goes with it: a server's connection that nobody holds any more is closed, so its
client reads the end. -/
open Std.Async Std.Net

def openEnd : Async TCP.Socket.Client := do
  let server ← TCP.Socket.Server.mk
  server.bind (SocketAddressV4.mk (.ofParts 127 0 0 1) 0)
  server.listen 128
  let client ← TCP.Socket.Client.mk
  client.connect (← server.getSockName)
  let _connection ← server.accept
  return client

/-- info: none -/
#guard_msgs in
#eval show IO _ from do
  let client ← openEnd.block
  return (← (client.recv? 1024).block).map ByteArray.size

/-- info: 0 -/
#guard_msgs in
#eval show IO Nat from do
  let files := return (← System.FilePath.readDir "/dev/fd").size
  let before : Nat ← files
  for _ in [0:10] do
    let opened ← IO.asTask (IO.FS.Handle.mk "/dev/null" .read)
    discard <| IO.wait (opened.bind fun file => .pure file)
  return (← files) - before
