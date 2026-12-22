import Std.Data.ByteSlice
import Lean.Shell
/-! Slices, texts out of bytes that are none, characters where there are none. -/
open Lean

/-- Numbers that look random and are the same everywhere. -/
def next (seed : UInt64) : UInt64 := seed * 6364136223846793005 + 1442695040888963407
def pick (seed : UInt64) (n : Nat) : Nat := (seed >>> 33).toNat % n

@[extern "lean_decode_lossy_utf8"] opaque decodeLossyUTF8 (bytes : @& ByteArray) : String

def parts : Array ByteArray := #["a", "é", "日", "🍀", "", "\x00", "zz"].map String.toUTF8 ++
  #[⟨#[0x80]⟩, ⟨#[0xc3]⟩, ⟨#[0xe6, 0x97]⟩, ⟨#[0xf0, 0x9f, 0x8d]⟩, ⟨#[0xed, 0xa0, 0x80]⟩, ⟨#[0xc0, 0x80]⟩, ⟨#[0xff]⟩, ⟨#[0xf4, 0x90, 0x80, 0x80]⟩]

def main : IO Unit := do
  let mut seed : UInt64 := 7
  let mut texts := #["".toSlice]
  for _ in [0:3000] do
    let mut bytes := ByteArray.empty
    for _ in [0:pick seed 9] do
      seed := next seed
      bytes := bytes ++ parts[pick seed parts.size]!
    seed := next seed
    let text := decodeLossyUTF8 bytes
    IO.println s!"{bytes} {repr text} {text.length} {text.utf8ByteSize} {text.toUTF8}"
    let slice := ((text.drop (pick seed 3)).dropEnd (pick (next seed) 3))
    let other := texts[pick seed texts.size]!
    IO.println s!"{hash slice} {hash slice == hash slice.copy} {decide (slice < other)} {decide (other < slice)} {slice == other}"
    texts := texts.push slice
    let (a, b) := (bytes.toByteSlice (pick seed 4) (pick (next seed) 20), text.toUTF8.toByteSlice (pick seed 4) (pick (next seed) 20))
    IO.println s!"{a == b} {a == a.toByteArray.toByteSlice}"
  for i in [0:8] do IO.println s!"{String.Pos.Raw.get! "aé日" ⟨i⟩}"
  IO.println s!"{profileit "x" {} (fun _ => 3 + 4)}"
