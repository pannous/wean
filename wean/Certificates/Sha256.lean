/-! SHA-256 (FIPS 180-4) in plain Lean, for the fingerprints of statements. -/
namespace Certificates

/-- The 32 bytes of a hash, as four words from the first byte on. -/
structure Digest where
  first : UInt64
  second : UInt64
  third : UInt64
  fourth : UInt64
  deriving BEq, DecidableEq, Inhabited, Repr

namespace Digest
def words (d : Digest) : Array UInt64 := #[d.first, d.second, d.third, d.fourth]
/-- A digest is spread evenly already. -/
instance : Hashable Digest := ⟨first⟩
instance : Ord Digest where
  compare a b := (compare a.first b.first).then <| (compare a.second b.second).then <| (compare a.third b.third).then (compare a.fourth b.fourth)
def pushTo (d : Digest) (bytes : ByteArray) : ByteArray :=
  d.words.foldl (init := bytes) fun bytes word => (Array.range 8).foldl (init := bytes) fun bytes i => bytes.push (word >>> (56 - 8 * i).toUInt64).toUInt8
def ofBytes? (bytes : ByteArray) (start : Nat := 0) : Option Digest :=
  let word (i : Nat) : UInt64 := (Array.range 8).foldl (init := (0 : UInt64)) fun (word : UInt64) k => word <<< 8 ||| (bytes.get! (start + 8 * i + k)).toUInt64
  if start + 32 ≤ bytes.size then some ⟨word 0, word 1, word 2, word 3⟩ else none
def hexDigits := "0123456789abcdef".toList.toArray
instance : ToString Digest where
  toString d := (d.pushTo .empty).foldl (init := "") fun text byte => (text.push hexDigits[byte.toNat / 16]!).push hexDigits[byte.toNat % 16]!
def ofString? (text : String) : Option Digest := do
  let digits ← text.toList.mapM fun c => hexDigits.idxOf? c
  if digits.length ≠ 64 then none
  let rec bytes : List Nat → ByteArray → ByteArray
    | high :: low :: rest, all => bytes rest (all.push (16 * high + low).toUInt8)
    | _, all => all
  ofBytes? (bytes digits .empty)
end Digest

namespace Sha256
def rounds : Array UInt32 := #[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]
structure State where
  a : UInt32 := 0x6a09e667
  b : UInt32 := 0xbb67ae85
  c : UInt32 := 0x3c6ef372
  d : UInt32 := 0xa54ff53a
  e : UInt32 := 0x510e527f
  f : UInt32 := 0x9b05688c
  g : UInt32 := 0x1f83d9ab
  h : UInt32 := 0x5be0cd19
def blockBytes := 64
@[inline] def rotate (x : UInt32) (by_ : UInt32) : UInt32 := x >>> by_ ||| x <<< (32 - by_)
/-- The state after the block of 64 bytes that begins at `start`. -/
def step (s : State) (bytes : ByteArray) (start : Nat) : State := Id.run do
  let mut w : Array UInt32 := Array.emptyWithCapacity 64
  for i in 0...16 do
    let byte (k : Nat) := (bytes.get! (start + 4 * i + k)).toUInt32
    w := w.push (byte 0 <<< 24 ||| byte 1 <<< 16 ||| byte 2 <<< 8 ||| byte 3)
  for i in 16...64 do
    let x := w[i - 15]!
    let y := w[i - 2]!
    w := w.push (w[i - 16]! + (rotate x 7 ^^^ rotate x 18 ^^^ x >>> 3) + w[i - 7]! + (rotate y 17 ^^^ rotate y 19 ^^^ y >>> 10))
  let mut (a, b, c, d, e, f, g, h) := (s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h)
  for i in 0...64 do
    let one := h + (rotate e 6 ^^^ rotate e 11 ^^^ rotate e 25) + ((e &&& f) ^^^ (~~~e &&& g)) + rounds[i]! + w[i]!
    let two := (rotate a 2 ^^^ rotate a 13 ^^^ rotate a 22) + ((a &&& b) ^^^ (a &&& c) ^^^ (b &&& c))
    h := g; g := f; f := e; e := d + one; d := c; c := b; b := a; a := one + two
  return ⟨s.a + a, s.b + b, s.c + c, s.d + d, s.e + e, s.f + f, s.g + g, s.h + h⟩
/-- The text, a one bit, zeros, and the length in bits in the last eight bytes of a block. -/
def padded (bytes : ByteArray) : ByteArray := Id.run do
  let bits := bytes.size.toUInt64 * 8
  let mut all := bytes.push 0x80
  for _ in 0...(blockBytes - (bytes.size + 9) % blockBytes) % blockBytes do all := all.push 0
  for i in 0...8 do all := all.push (bits >>> (56 - 8 * i).toUInt64).toUInt8
  return all
end Sha256

open Sha256 in
def sha256 (bytes : ByteArray) : Digest := Id.run do
  let all := padded bytes
  let mut s : State := {}
  for i in 0...all.size / blockBytes do s := step s all (i * blockBytes)
  let two (x y : UInt32) := x.toUInt64 <<< 32 ||| y.toUInt64
  return ⟨two s.a s.b, two s.c s.d, two s.e s.f, two s.g s.h⟩
end Certificates
