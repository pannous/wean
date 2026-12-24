/-!
Records in the order they were added, each found again by its key: the terms of the store, the constants, and every
cache. The latest records can be taken back, so what one declaration made goes when its check is done.
-/

namespace Kernel

/-- What a record is found by. -/
class Keyed (α : Type) (κ : outParam Type) where
  key : α → κ

instance : Keyed (κ × ν) κ := ⟨Prod.fst⟩

namespace Table
def firstSlots := 16
/-- From so many slots on a table is large: it is kept denser and widened by less, as its slots take the memory that the records need. -/
def largeFrom := 16777216
/-- A table's slots stay at least this many times its records. -/
@[inline] def slotsPerRecord (slots : Nat) : Nat := if slots < largeFrom then 4 else 2
/-- As every record gets its slot anew when a table is widened, that is to happen seldom. -/
@[inline] def widening (slots : Nat) : Nat := if slots < largeFrom then 4 else 2
end Table

/-- `slots` is a hash index into `records`: a record's place counted from 1, or 0 where no record is. -/
structure Table (α : Type) where
  records : Array α := #[]
  slots : Array Nat := .replicate Table.firstSlots 0
  deriving Inhabited

abbrev Map (κ ν : Type) := Table (κ × ν)
abbrev Set (κ : Type) := Map κ Unit

namespace Table


/-- 2^32 divided by the golden ratio, an odd number. -/
def spreading : UInt64 := 0x9e3779b9

/-- The slot a search for a key of this hash starts from. The hash of a number is that number, and keys with numbers in a row would
fill rows of slots, through which every search goes to the end: so the hash is spread first. As the factor is odd, the
low bits of the product differ where those of the hashes do: numbers in a row never meet. -/
@[inline] def firstSlot (slots : Array Nat) (hash : UInt64) : Nat :=
  ((hash * spreading).toUSize &&& (slots.size.toUSize - 1)).toNat

/-- The first slot from this one on that holds the record sought or none. -/
@[specialize] partial def slotFrom (table : Table α) (isSought : α → Bool) (slot : Nat) : Nat :=
  match table.slots[slot]! with
  | 0 => slot
  | place + 1 =>
    if (table.records[place]?).any isSought then slot
    else slotFrom table isSought (if slot + 1 < table.slots.size then slot + 1 else 0)

/-- The slot that holds the record sought, whose key has this hash, or the empty one where it belongs. Who seeks so needs
no key made. -/
@[inline] def slotWhere (table : Table α) (hash : UInt64) (isSought : α → Bool) : Nat :=
  table.slotFrom isSought (firstSlot table.slots hash)

/-- The record of a slot that a search has given. -/
@[inline] def recordAt? (table : Table α) (slot : Nat) : Option α :=
  match table.slots[slot]! with
  | 0 => none
  | place + 1 => table.records[place]?

@[inline] def findWhere? (table : Table α) (hash : UInt64) (isSought : α → Bool) : Option α :=
  if table.records.isEmpty then none else table.recordAt? (table.slotWhere hash isSought)

variable [Keyed α κ] [BEq κ] [Hashable κ]

@[inline] def slotOf (table : Table α) (key : κ) : Nat := table.slotWhere (hash key) (Keyed.key · == key)

@[inline] def find? (table : Table α) (key : κ) : Option α := table.findWhere? (hash key) (Keyed.key · == key)

@[inline] def contains (table : Table α) (key : κ) : Bool := (table.find? key).isSome

/-- The table with `widening` times the slots. -/
@[specialize] def widened (table : Table α) : Table α := Id.run do
  let { records, slots } := table
  -- of the old slots only the count is needed: they are given back before the wider ones are made
  let size := slots.size * widening slots.size
  let mut table := { records, slots := .replicate size 0 }
  for place in [0:table.records.size] do
    if let some record := table.records[place]? then
      let slot := table.slotOf (Keyed.key record)
      table := { table with slots := table.slots.set! slot (place + 1) }
  return table

@[inline] def put (table : Table α) (slot : Nat) (record : α) : Table α :=
  let { records, slots } := table
  -- the size is read after the push: read of the old array, it would keep that one, and the push would copy it
  let records := records.push record
  { records, slots := slots.set! slot records.size }

@[specialize] def putWidened (table : Table α) (record : α) : Table α :=
  let table := table.widened
  table.put (table.slotOf (Keyed.key record)) record

/-- The record added, in the slot that the search for its key has given. -/
@[inline] def addAt (table : Table α) (slot : Nat) (record : α) : Table α :=
  if (table.records.size + 1) * slotsPerRecord table.slots.size ≤ table.slots.size then table.put slot record else table.putWidened record

/-- The record added, whose key is new to the table. -/
@[specialize] def add (table : Table α) (record : α) : Table α := table.addAt (table.slotOf (Keyed.key record)) record

/-- The table without the latest records, as long as they are unwanted. -/
@[specialize] partial def withdrawn (table : Table α) (unwanted : α → Bool) : Table α :=
  match table.records.back? with
  | none => table
  | some record =>
    if !unwanted record then table else
    let slot := table.slotOf (Keyed.key record)
    let { records, slots } := table
    withdrawn { records := records.pop, slots := slots.set! slot 0 } unwanted

end Table

/-- The value found for a key. -/
@[inline] def Map.value? [BEq κ] [Hashable κ] (map : Map κ ν) (key : κ) : Option ν :=
  (Table.find? map key).map Prod.snd

@[inline] def Set.including [BEq κ] [Hashable κ] (set : Set κ) (key : κ) : Set κ :=
  if set.contains key then set else set.add (key, ())

end Kernel
