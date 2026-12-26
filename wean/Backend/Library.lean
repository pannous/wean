import wean.Backend.Layout
import wean.Backend.Names
import wean.Backend.Wasm
import wean.Runtime.Note

/-!
A library is a module that programs are made on: they hold what it does not have, and share its memory and its table with it. Its
index says where its parts are. Code may be there twice, a place never: the place of a constant and that in the table
stand in the index whether the function is exported or not.
-/

namespace Backend
open Lean Wasm

/-! ## Rows by their keys -/

/-- For each key a value, in the order of the keys. -/
structure Rows where
  bytes : ByteArray := .empty
  /-- Where the first row begins. -/
  start : Nat := 0
  count : Nat := 0

namespace Rows

def keyBytes : Nat := 8
def rowBytes : Nat := 2 * keyBytes

def numberAt (bytes : ByteArray) (place : Nat) : Nat :=
  keyBytes.fold (init := 0) fun at_ _ value => value ||| bytes[place + at_]!.toNat <<< (8 * at_)

partial def find? (rows : Rows) (key : UInt64) : Option Nat := search 0 rows.count
where
  search (low high : Nat) : Option Nat :=
    if low ≥ high then none else
    let middle := (low + high) / 2
    let place := rows.start + middle * rowBytes
    let found := (numberAt rows.bytes place).toUInt64
    if found == key then some (numberAt rows.bytes (place + keyBytes))
    else if found < key then search (middle + 1) high else search low middle

/-- Fails if two rows have one key. -/
def write (rows : Array (UInt64 × Nat)) : IO (Writer Unit) := do
  let rows := rows.qsort (·.1 < ·.1)
  for row in rows, next in rows.toSubarray 1 do
    if row.1 == next.1 then throw <| IO.userError s!"two names have the hash {row.1}"
  return for (key, value) in rows do littleEndian keyBytes key.toNat; littleEndian keyBytes value

end Rows

/-! ## The index -/

/-- Where the parts of a module are that all programs on it have to know. -/
structure Bounds where
  /-- Where the static data ends. -/
  dataEnd : Nat
  /-- The next place in the table. -/
  tableEnd : Nat
  /-- The tables of what can be asked for by name, and of the modules that the start initializes. -/
  functions : Nat
  modules : Nat
  deriving Inhabited

/-- What the stamp of a library begins with: its programs have to have addresses of the same width. -/
def Width.stampStart : Width → String
  | .narrow => ""
  | .wide => "wide-"

structure Library where
  /-- The name of all that it exports for programs, of its bytes: programs do not fit another library. -/
  stamp : String
  bounds : Bounds
  /-- Of each module that it has, what tells whether it is still the same. -/
  modules : Rows
  /-- The number that a function is exported under. -/
  functions : Rows
  /-- The place in the table. -/
  elements : Rows
  /-- The address of a constant. -/
  constants : Rows

def Library.width (library : Library) : Width :=
  if library.stamp.startsWith Width.wide.stampStart then .wide else .narrow

deriving instance Hashable for IR.VarId, IR.JoinPointId, IR.IRType, IR.Arg, IR.LitVal, IR.CtorInfo, IR.Expr, IR.Param
deriving instance Hashable for IR.FnBody, IR.Alt
deriving instance Hashable for IRPhases

/-- What tells a module's functions from those it had before. -/
def fingerprint (declarations : Array IR.Decl) : UInt64 :=
  declarations.foldl (init := 7) fun mark declaration =>
    let body := match declaration with | .fdecl (body := body) .. => hash body | .extern .. => 0
    [hash declaration.name, hash declaration.params, hash declaration.resultType, body].foldl mixHash mark

def fingerprintOf (env : Environment) (module : Nat) : UInt64 := fingerprint (IR.declMapExt.getModuleIREntries env module)

/-- What a plugin that has a module shows it as, for those that are made with it: another state of the module is another name. -/
def markOf (env : Environment) (module : Nat) : String := Note.markOf env.header.modules[module]!.module (fingerprintOf env module)

/-- By which the index knows a name: a program may have another function of that name in a module of its own. -/
def Names.key? (names : Names) (name : Name) : Option (Nat × UInt64) := do
  let (module, written) ← match names.origins[name]? with
    | some origin => some origin
    | none => (names.env.getModuleIdxFor? name).map fun module => (module, name)
  let { module := holder, .. } ← names.env.header.modules[module]?
  return (module, Layout.keyIn holder written)

namespace Library

def writeText (value : String) : Writer Unit := do
  littleEndian Rows.keyBytes value.utf8ByteSize
  raw value.toUTF8

/-- All behind the stamp. `rows`: the modules, functions, elements and constants. -/
def write (bounds : Bounds) (rows : List (Array (UInt64 × Nat))) : IO (Writer Unit) := do
  let rows ← rows.mapM fun rows => return (rows.size, ← Rows.write rows)
  return do
    for number in [bounds.dataEnd, bounds.tableEnd, bounds.functions, bounds.modules] do
      littleEndian Rows.keyBytes number
    for (count, write) in rows do littleEndian Rows.keyBytes count; write

abbrev Reader := ReaderT ByteArray <| StateM Nat

def number : Reader Nat := do
  let place ← getModify (· + Rows.keyBytes)
  return Rows.numberAt (← read) place

def text : Reader String := do
  let size ← number
  let place ← getModify (· + size)
  return String.fromUTF8! ((← read).extract place (place + size))

def rows : Reader Rows := do
  let count ← number
  let start ← getModify (· + count * Rows.rowBytes)
  return { bytes := ← read, start, count }

def ofIndex : Reader Library := do
  let stamp ← text
  let bounds := { dataEnd := ← number, tableEnd := ← number, functions := ← number, modules := ← number }
  return { stamp, bounds, modules := ← rows, functions := ← rows, elements := ← rows, constants := ← rows }

def read (index : System.FilePath) : IO Library :=
  return (ofIndex.run (← IO.FS.readBinFile index)).run' 0

/-- Of each module of the program, whether the library has it. One that is not the same in both would be there twice, with
all that it keeps. -/
def holds (library : Library) (env : Environment) : IO (Array Bool) :=
  env.header.moduleNames.mapIdxM fun index module => do
    let some mark := library.modules.find? (hash module) | return false
    unless mark == (fingerprintOf env index).toNat do
      throw <| IO.userError s!"the library that the program is made on was made of another {module}"
    return true

end Library

/-- Whether a function is of use to one other alone, as Lean's compiler makes them: a closed term, the body of a closure, the form
with boxes. An engine takes only so many exports, so these are none; a program that needs one has it itself. -/
partial def isOfOneFunction : Name → Bool
  | .str front part =>
    part == "_boxed" || part.startsWith "_closed_" || part.startsWith "_lam_" || isOfOneFunction front
  | .num front _ => isOfOneFunction front
  | .anonymous => false

end Backend
