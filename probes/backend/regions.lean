import Lean.CompactedRegion
/-! Values that go into a module file and come back: numbers around the limits of small ones, with and without sign, and
what is shared, computed later or of plain bytes. -/
open Lean

structure Mixed where
  naturals : Array Nat
  integers : Array Int
  words : Array UInt32
  longs : Array UInt64
  floats : Array Float
  bytes : ByteArray
  text : String
  later : Thunk Nat
  task : Task String
  flags : Array (Bool × Char × UInt8)

def limits : Array Nat := #[0, 1, 2^29, 2^30 - 1, 2^30, 2^31 - 1, 2^31, 2^32 - 1, 2^32, 2^63 - 1, 2^63, 2^64, 10^40]

def sample : Mixed where
  naturals := limits
  integers := limits.flatMap fun (n : Nat) => #[Int.ofNat n, -Int.ofNat n]
  words := limits.map (·.toUInt32)
  longs := limits.map (·.toUInt64)
  floats := #[0.5, -3.25, 1e300]
  bytes := ⟨#[1, 2, 255]⟩
  text := "grün ∀"
  later := .mk fun _ => 7 * 6
  task := .spawn fun _ => "done"
  flags := #[(true, 'x', 3), (false, '∀', 255)]

def show' (m : Mixed) : IO Unit := do
  IO.println s!"{m.naturals}\n{m.naturals.map (· + 1)}\n{m.integers}\n{m.integers.map (· - 1)}\n{m.integers.map (-·)}"
  IO.println s!"{m.integers.map (·.natAbs)} {m.integers.map (decide <| · < 0)} {m.integers.map (·.toInt64)}"
  IO.println s!"{m.integers == sample.integers} {m.naturals == limits} {m.integers.map (· / 3)} {m.integers.map (· * 5)}"
  IO.println s!"{m.words} {m.longs} {m.floats} {m.bytes} {m.text} {m.later.get} {m.task.get}"
  IO.println s!"{m.flags.map fun (a, b, c) => (a, b.toNat, c)}"

/-- With "save" it only writes the file, with "load" it only reads it, else both. -/
unsafe def main (arguments : List String) : IO Unit := do
  let path : System.FilePath := ⟨arguments[1]?.getD "probes/backend/regions.tmp"⟩
  let does (what : String) := arguments[0]?.all (· == what)
  if does "save" then
    discard <| CompactedRegion.save path `sample sample #[] none
    try discard <| CompactedRegion.save (path.withExtension "no") `f (fun (n : Nat) => n + limits.size) #[] none
    catch error => IO.println error
  if does "load" then
    let (mixed, region) ← CompactedRegion.read (α := Mixed) path #[]
    show' mixed
    -- into another file, whose values partly lie in the first
    let beside := path.withExtension "more"
    discard <| CompactedRegion.save beside `other (mixed.integers, mixed.text, #[mixed.naturals, #[5]]) #[region] none
    IO.println s!"{decide ((← beside.metadata).byteSize < 400)}"
    let (again, _) ← CompactedRegion.read (α := Array Int × String × Array (Array Nat)) beside #[region]
    IO.println s!"{again}"
    IO.FS.removeFile beside
