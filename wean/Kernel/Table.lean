/-!
Records in the order they were added, each found again by its key: the terms of the store, the constants, and every
cache. The latest records can be taken back, so what one declaration made goes when its check is done.
-/

namespace Kernel

/-- What a record is found by. -/
class Keyed (α : Type) (κ : outParam Type) where
  key : α → κ

instance : Keyed (κ × ν) κ := ⟨Prod.fst⟩

/-- `slots` is a hash index into `records`: a record's place counted from 1, or 0 where no record is. -/
structure Table (α : Type) where
  records : Array α := #[]
  slots : Array Nat := #[]
  deriving Inhabited

abbrev Map (κ ν : Type) := Table (κ × ν)
abbrev Set (κ : Type) := Map κ Unit

namespace Table

def firstSlots := 16
/-- A table's slots stay at least this many times its records. -/
def slotsPerRecord := 4

variable [Keyed α κ] [BEq κ] [Hashable κ]

/-- 2^32 divided by the golden ratio, an odd number. -/
def spreading : UInt64 := 0x9e3779b9

/-- The slot a search for the key starts from. The hash of a number is that number, and keys with numbers in a row would
fill rows of slots, through which every search goes to the end: so the hash is spread first. As the factor is odd, the
low bits of the product differ where those of the hashes do: numbers in a row never meet. -/
@[inline] def firstSlot (slots : Array Nat) (key : κ) : Nat :=
  ((hash key * spreading).toUSize &&& (slots.size.toUSize - 1)).toNat

/-- The slot that holds the record of this key, or the empty one where it belongs. -/
@[specialize] partial def slotOf (table : Table α) (key : κ) : Nat :=
  let rec search (slot : Nat) : Nat :=
    match table.slots[slot]! with
    | 0 => slot
    | place + 1 =>
      if (table.records[place]?).any (Keyed.key · == key) then slot
      else search (if slot + 1 < table.slots.size then slot + 1 else 0)
  search (firstSlot table.slots key)

/-- The record of a slot that a search has given. -/
@[inline] def recordAt? (table : Table α) (slot : Nat) : Option α :=
  match table.slots[slot]! with
  | 0 => none
  | place + 1 => table.records[place]?

@[specialize] def find? (table : Table α) (key : κ) : Option α :=
  if table.records.isEmpty then none else table.recordAt? (table.slotOf key)

@[inline] def contains (table : Table α) (key : κ) : Bool := (table.find? key).isSome

/-- The index made anew for so many slots. -/
@[specialize] def widened (table : Table α) (slots : Nat) : Table α := Id.run do
  let mut table := { table with slots := .replicate slots 0 }
  for place in [0:table.records.size] do
    if let some record := table.records[place]? then
      let slot := table.slotOf (Keyed.key record)
      table := { table with slots := table.slots.set! slot (place + 1) }
  return table

/-- The table with a slot for one record more. -/
@[inline] def withRoom (table : Table α) : Table α :=
  if (table.records.size + 1) * slotsPerRecord ≤ table.slots.size then table
  else table.widened (Nat.max firstSlots (table.slots.size * 2))

/-- The record added, in the slot that the search for its key has given. -/
@[inline] def addAt (table : Table α) (slot : Nat) (record : α) : Table α :=
  let { records, slots } := table
  -- the size is read after the push: read of the old array, it would keep that one, and the push would copy it
  let records := records.push record
  { records, slots := slots.set! slot records.size }

/-- The record added, whose key is new to the table. -/
@[specialize] def add (table : Table α) (record : α) : Table α :=
  let table := table.withRoom
  table.addAt (table.slotOf (Keyed.key record)) record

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
