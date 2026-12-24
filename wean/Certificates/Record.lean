import Certificates.Axioms
/-! A certificate as a line of text, and an index over many that is mapped, not read (notes/certificates.md). -/
open Lean
namespace Certificates

def RECORD_FORMAT := 1

structure Axiom where
  name : String
  fingerprint : String
  deriving ToJson, FromJson, BEq, Hashable, Inhabited
/-- A file by its content. -/
structure FileDigest where
  name : String
  sha256 : String
  deriving ToJson, FromJson, BEq, Hashable, Inhabited
/-- Who checked: `files` are the programs that ran, the one with the kernel among them. The name is for people. -/
structure Checker where
  name : String
  lean : String := Lean.versionString
  files : Array FileDigest
  deriving ToJson, FromJson, BEq, Hashable, Inhabited
/-- Where a statement is proven, for people and for search; nothing rests on it. -/
structure Place where
  name : String
  module : String
  deriving ToJson, FromJson, BEq, Hashable, Inhabited
/-- `question`, `export` and `constants` are wap's. -/
structure Record where
  format : Nat := RECORD_FORMAT
  statement : String
  axioms : Array Axiom
  uses : Array String := #[]
  checkers : Array Checker
  places : Array Place := #[]
  question? : Option String := none
  export? : Option String := none
  constants? : Option (Array String) := none
  deriving ToJson, FromJson, Inhabited

def Record.line (r : Record) : String := (toJson r).compress
def Record.ofLine? (line : String) : Except String Record := do
  let json ← Json.parse line
  let format ← json.getObjValAs? Nat "format"
  unless format == RECORD_FORMAT do throw s!"a record of format {format}; this reads {RECORD_FORMAT}"
  let record : Record ← fromJson? json
  if (Digest.ofString? record.statement).isNone then throw s!"{record.statement} is no fingerprint"
  return record

/-- What tells quickly whether a file is another one: its size, its date, and its place on the disk with its name. -/
structure Stamp where
  size : UInt64
  modified : IO.FS.SystemTime
  inode : String
  deriving BEq
/-- A checker at work: the files that it runs from, and what tells quickly that they were not touched. -/
structure Running where
  checker : Checker
  paths : Array System.FilePath
  stamps : Array Stamp

namespace Running
def digestOf (file : System.FilePath) : IO FileDigest := do
  let said ← IO.Process.run { cmd := "shasum", args := #["-a", "256", file.toString] }
  let digest := (said.takeWhile (· != ' ')).toString
  if (Digest.ofString? digest).isNone then throw <| .userError s!"no sha256 of {file}: {said}"
  return { name := file.fileName.getD file.toString, sha256 := digest }
def stampOf (file : System.FilePath) : IO Stamp := do
  let { byteSize := size, modified, .. } ← file.metadata
  return { size, modified, inode := ← IO.Process.run { cmd := "ls", args := #["-diL", file.toString] } }
def isUntouched (r : Running) : IO Bool := return (← r.paths.mapM stampOf) == r.stamps
def isSame (r : Running) : IO Bool := return (← r.paths.mapM digestOf) == r.checker.files

def start (name : String) (paths : Array System.FilePath) : IO Running := do
  if paths.isEmpty then throw <| .userError s!"no file says which program {name} is"
  let stamps ← paths.mapM stampOf
  return { checker := { name, files := ← paths.mapM digestOf }, paths, stamps }

def refuse (r : Running) : IO Unit := throw <| .userError s!"the files of {r.checker.name} changed while it ran, so nobody can say what checked: no records"
/-- Refuses if a file was touched. -/
def assertUntouched (r : Running) : IO Unit := do unless ← r.isUntouched do r.refuse
/-- Refuses if a file is another one than at the start. -/
def assertSame (r : Running) : IO Unit := do
  r.assertUntouched
  unless ← r.isSame do r.refuse
/-- Refuses if a file is another one than at the start; one that was not touched is not read again. -/
def assertStill (r : Running) : IO Unit := do unless (← r.isUntouched) || (← r.isSame) do r.refuse
end Running

/-- What an answer rests on and who vouches for it: the same for most records, so each is kept once. -/
structure Ground where
  axioms : Array Axiom
  uses : Array String
  checkers : Array Checker
  deriving BEq, Hashable, Inhabited

/-- An index file: a row for each record, sorted by fingerprint. The rows and the places are bytes, so nothing of them is read before it is
asked for. -/
structure Index where
  format : String
  grounds : Array Ground
  rows : ByteArray
  places : ByteArray
  deriving Inhabited

namespace Index
def FORMAT := "wean index 2"
def DIGEST_BYTES := 32
/-- the number of the ground and where the places begin -/
def NUMBER_BYTES := 8
def ROW_BYTES := DIGEST_BYTES + 2 * NUMBER_BYTES
/-- the key that says where an index is mapped -/
def KEY := `Certificates.Index

def pushNumber (n : Nat) (bytes : ByteArray) : ByteArray := (Array.range NUMBER_BYTES).foldl (init := bytes) fun bytes i => bytes.push (n.toUInt64 >>> (8 * (NUMBER_BYTES - 1 - i)).toUInt64).toUInt8
def numberAt (bytes : ByteArray) (at_ : Nat) : Nat := (Array.range NUMBER_BYTES).foldl (init := 0) fun n i => n * 256 + (bytes.get! (at_ + i)).toNat

def size (index : Index) : Nat := index.rows.size / ROW_BYTES
def digestAt (index : Index) (row : Nat) : Digest := ⟨word 0, word 1, word 2, word 3⟩
where word (i : Nat) : UInt64 := (numberAt index.rows (row * ROW_BYTES + i * NUMBER_BYTES)).toUInt64
def groundAt (index : Index) (row : Nat) : Nat := numberAt index.rows (row * ROW_BYTES + DIGEST_BYTES)
def placesFrom (index : Index) (row : Nat) : Nat := if row < index.size then numberAt index.rows (row * ROW_BYTES + DIGEST_BYTES + NUMBER_BYTES) else index.places.size

def recordAt (index : Index) (row : Nat) : Record :=
  let ground := index.grounds[index.groundAt row]!
  let text := String.fromUTF8! (index.places.extract (index.placesFrom row) (index.placesFrom (row + 1)))
  let places := (text.splitOn "\n").filterMap fun line => match line.splitOn "\t" with
    | [name, module] => some { name, module : Place }
    | _ => none
  { statement := toString (index.digestAt row), axioms := ground.axioms, uses := ground.uses, checkers := ground.checkers, places := places.toArray }

/-- The first row that is not before a fingerprint. -/
partial def lowerBound (index : Index) (sought : Digest) (low high : Nat) : Nat :=
  if low ≥ high then low else
    let middle := (low + high) / 2
    if compare (index.digestAt middle) sought == .lt then lowerBound index sought (middle + 1) high else lowerBound index sought low middle

/-- All records of a statement: each stands for itself, with its own axioms and checkers. -/
partial def find (index : Index) (sought : Digest) : Array Record := go (index.lowerBound sought 0 index.size) #[]
where go (row : Nat) (found : Array Record) : Array Record :=
  if row < index.size && index.digestAt row == sought then go (row + 1) (found.push (index.recordAt row)) else found

/-- Records with one statement and one ground become one, with the places of both. -/
def ofRecords (records : Array Record) : Except String Index := do
  let mut numbers : Std.HashMap Ground Nat := {}
  let mut grounds := #[]
  let mut keyed : Array (Digest × Nat × Array Place) := Array.mkEmpty records.size
  for r in records do
    let some digest := Digest.ofString? r.statement | throw s!"{r.statement} is no fingerprint"
    let ground : Ground := { axioms := r.axioms, uses := r.uses, checkers := r.checkers }
    let number := numbers.getD ground grounds.size
    if number == grounds.size then
      numbers := numbers.insert ground number
      grounds := grounds.push ground
    keyed := keyed.push (digest, number, r.places)
  let sorted := keyed.qsort fun a b => match compare a.1 b.1 with | .lt => true | .gt => false | .eq => a.2.1 < b.2.1
  let mut rows := ByteArray.emptyWithCapacity (sorted.size * ROW_BYTES)
  let mut places := ByteArray.empty
  let mut last : Option (Digest × Nat) := none
  for (digest, ground, found) in sorted do
    unless last == some (digest, ground) do rows := pushNumber places.size (pushNumber ground (digest.pushTo rows))
    last := some (digest, ground)
    for place in found do places := places ++ s!"{place.name}\t{place.module}\n".toUTF8
  return { format := FORMAT, grounds, rows, places }

def save (index : Index) (file : System.FilePath) : IO Unit := do discard <| unsafe CompactedRegion.save file KEY index #[] none
/-- Maps an index. The file is taken as it is: it is one that the reader made or trusts, as a module's own file is. -/
def load (file : System.FilePath) : IO Index := do
  let (index, _) ← unsafe CompactedRegion.read (α := Index) file #[]
  unless index.format == FORMAT do throw <| .userError s!"{file} is an index of format {index.format}; this reads {FORMAT}"
  return index
end Index
end Certificates
