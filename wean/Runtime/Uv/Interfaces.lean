import wean.Runtime.Uv.Net

/-! The interfaces of the net that are at work, after `uv_interface_addresses`. -/

namespace Runtime
namespace C
@[extern wasm "c.getifaddrs"] opaque getifaddrs (to : Address) : BaseIO Address
@[extern wasm "c.freeifaddrs"] opaque freeifaddrs (first : Wide) : BaseIO Unit
end C

namespace Uv
open Std.Net

/-! Where the parts of C's `ifaddrs` stand. -/
def interfaceNameAt : Wide := 8
def interfaceFlagsAt : Wide := 16
def interfaceAddressAt : Wide := 24
def interfaceMaskAt : Wide := 32

@[inline] def isUp : UInt64 := 0x1
@[inline] def isRunning : UInt64 := 0x40
@[inline] def isOwn : UInt64 := 0x8

/-- One of C's list. An interface has an entry for each address and one for itself. -/
structure Entry where
  name : String
  isLoopback : Bool
  family : UInt64
  address : Wide
  mask : Wide

partial def entriesFrom (place : Wide) : BaseIO (List Entry) := do
  if place == 0 then return []
  let flags ← numberAt (place + interfaceFlagsAt) 4
  let address ← pointerAt (place + interfaceAddressAt)
  let rest ← entriesFrom (← pointerAt place)
  if flags &&& isUp == 0 || flags &&& isRunning == 0 || address == 0 then return rest
  let family ← if (← netNumbers).statesSize then numberAt (address + 1) 1 else numberAt address 2
  let name : String := valueAt (← textOfC (← pointerAt (place + interfaceNameAt)))
  let mask ← pointerAt (place + interfaceMaskAt)
  return { name, isLoopback := flags &&& isOwn != 0, family, address, mask } :: rest

/-- The address of the hardware, in the entry of an interface for itself. -/
def hardwareAddress? (entry : Entry) : IO (Option MACAddr) := do
  let place ← match ← system with
    | .macArm =>
      unless entry.family == 18 do return none
      pure (entry.address + 8 + (← numberAt (entry.address + 5) 1))
    | .linuxArm | .linuxX86 =>
      unless entry.family == 17 do return none
      pure (entry.address + 12)
  let bytes ← bytesOfC place 6
  return some { octets := .ofFn fun i => bytes.get! i }

/-- The address in a `sockaddr` of this family; one of zeros where there is none. -/
def ipAt? (family : UInt64) (place : Wide) : IO (Option IPAddr) := do
  let numbers ← netNumbers
  let bytes (start size : Address) : IO ByteArray :=
    if place == 0 then pure (zeros size.toNat) else bytesOfC (place + start.toUInt64) size
  if family == AddressFamily.code numbers .ipv4 then return some (.v4 (ipv4From (← bytes 4 4) 0))
  if family == AddressFamily.code numbers .ipv6 then return some (.v6 (ipv6From (← bytes 8 16) 0))
  return none

@[export lean_uv_interface_addresses]
def interfaces : IO (Array InterfaceAddress) := do
  if failed (← C.getifaddrs rowAt) then
    throw (.invalidArgument none 22 "failed to get interface addresses")
  let first ← load64 rowAt
  try
    let entries ← entriesFrom first
    let hardware ← entries.filterMapM fun entry => return (← hardwareAddress? entry).map (entry.name, ·)
    let mut found := #[]
    for entry in entries do
      if let some address ← ipAt? entry.family entry.address then
        if let some netMask ← ipAt? entry.family entry.mask then
          -- one with a second name after a colon has the hardware of the first
          let physicalAddress := (hardware.lookup ((entry.name.splitOn ":").headD "")).getD { octets := .replicate 6 0 }
          found := found.push { name := entry.name, physicalAddress, isLoopback := entry.isLoopback, address, netMask }
    return found
  finally C.freeifaddrs first

end Uv
end Runtime
