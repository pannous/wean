import Std.Internal.UV.TCP
import Std.Internal.UV.UDP
import Std.Internal.UV.DNS
import Std.Net
open Std.Internal.UV Std.Net

/-! Connections, datagrams, names and addresses on this machine. -/

def get [Nonempty α] (promise : IO.Promise (Except IO.Error α)) : IO α := do
  match ← IO.wait promise.result? with
  | some result => IO.ofExcept result
  | none => throw (.userError "given up")

def shown (act : IO Unit) : IO Unit := do
  try act catch error => IO.println s!"error: {error}"

def text (bytes : ByteArray) : String := String.fromUTF8! bytes
def here : SocketAddressV4 := ⟨.ofParts 127 0 0 1, 0⟩

def connections (address : SocketAddress) : IO Unit := do
  let server ← TCP.Socket.new
  server.bind address
  server.listen 16
  let own ← server.getSockName
  let client ← TCP.Socket.new
  client.noDelay
  let accepted ← server.accept
  get (← client.connect own)
  let other ← get accepted
  IO.println s!"{(← other.getSockName) == own} {(← client.getPeerName) == own}"
  get (← client.send #["hello ".toUTF8, "server".toUTF8])
  IO.println s!"{(← get (← other.recv? 100)).map text}"
  let big := ByteArray.mk (.replicate 3000000 7)
  let sending ← client.send #[big]
  let mut count := 0
  while count < big.size do
    let some bytes ← get (← other.recv? 65536) | break
    count := count + bytes.size
  get sending
  IO.println s!"{count}"
  let open_ ← other.recv? 10
  shown do discard <| other.recv? 10
  let _ := open_.result?
  other.cancelRecv
  get (← client.shutdown)
  IO.println s!"{← get (← other.waitReadable)} {(← get (← other.recv? 10)).isNone}"
  shown do discard <| client.send #["late".toUTF8]
  get (← other.send #["back".toUTF8])
  IO.println s!"{(← get (← client.recv? 10)).map text}"
  let second ← TCP.Socket.new
  second.bind own
  shown do second.listen 1
  shown do get (← (← TCP.Socket.new).connect own)
  IO.println s!"{match ← server.tryAccept with | .ok (some _) => "one" | .ok none => "none" | .error e => toString e}"

def datagrams : IO Unit := do
  let (one, two) := (← UDP.Socket.new, ← UDP.Socket.new)
  one.bind here
  let own ← one.getSockName
  get (← two.send #["da".toUTF8, "ta".toUTF8] (some own))
  let (bytes, sender) ← get (← one.recv 100)
  IO.println s!"{text bytes} {sender.isSome}"
  shown do discard <| two.send #["x".toUTF8] none
  two.connect own
  shown do two.connect own
  get (← two.send #["more".toUTF8] none)
  get (← one.waitReadable)
  IO.println s!"{text (← get (← one.recv 2)).1}"
  one.setTTL 3
  one.setBroadcast true
  one.setMulticastLoop true
  one.setMulticastTTL 2
  shown do one.setTTL 300
  one.setMembership (.v4 (.ofParts 224 0 0 251)) none 1

def main : IO Unit := do
  connections (.v4 here)
  connections (.v6 ⟨.ofParts 0 0 0 0 0 0 0 1, 0⟩)
  datagrams
  shown do IO.println s!"{(← TCP.Socket.new).getSockName |> fun _ => ""}"; discard <| (← TCP.Socket.new).getSockName
  shown do discard <| (← TCP.Socket.new).send #["x".toUTF8]
  shown do discard <| (← TCP.Socket.new).recv? 5
  shown do discard <| (← TCP.Socket.new).shutdown
  let refused ← TCP.Socket.new
  shown do get (← refused.connect (.v4 ⟨.ofParts 127 0 0 1, 1⟩))
  for address in ["1.2.3.4", "1.2.3", "01.2.3.4", "255.255.255.256", "1.2.3.4 ", "", "0.0.0.0", "1_0.2.3.4"] do
    IO.println s!"{address}: {IPv4Addr.ofString address}"
  for address in ["::1", "::", "2001:db8:0:0:1:0:0:1", "::ffff:1.2.3.4", "fe80::1%lo0", "1::2::3", "12345::", "::1.02.3.4"] do
    IO.println s!"{address}: {IPv6Addr.ofString address}"
  IO.println s!"{(← get (← DNS.getAddrInfo "localhost" "80" 1)).toList.eraseDups.map fun | .v4 a => toString a | .v6 a => toString a}"
  shown do discard <| get (← DNS.getAddrInfo "no.such.name.invalid" "80" 0)
  shown do discard <| DNS.getAddrInfo "ä" "80" 0
  let (name, service) ← get (← DNS.getNameInfo (.v4 ⟨.ofParts 127 0 0 1, 53⟩))
  IO.println s!"{name} {service}"
