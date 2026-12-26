import Lean.Environment

/-! What a module's file says of it before all else, read alone: the file's memory is given back at once. -/

open Lean
namespace Backend

/-- The name in memory of its own. -/
def ownName : Name → Name
  | .anonymous => .anonymous
  | .str front part => .str (ownName front) (.fromUTF8! part.toUTF8)
  | .num front part => .num (ownName front) part

/-- What a module's file says of it. -/
structure Head where
  /-- Whether it tells what it imports for the compiler alone. -/
  isModule : Bool
  /-- Each with whether it is for the compiler alone. -/
  imports : Array (Name × Bool)

/-- The head, and the file's memory. Not inlined, and the list is a new one even when it is
empty: when this returns, nothing refers to that memory any more, so that it can be given back. -/
@[noinline] def headAndRegion (file : System.FilePath) : IO (Head × CompactedRegion) := do
  let (data, region) ← readModuleData file
  let imports ← data.imports.foldlM (init := #[]) fun list entry => return list.push (ownName entry.module, entry.isMeta)
  return ({ isModule := data.isModule, imports }, region)

unsafe def headFreed (file : System.FilePath) : IO Head := do
  let (head, region) ← headAndRegion file
  region.free
  return head
@[implemented_by headFreed]
def headOf (file : System.FilePath) : IO Head := return (← headAndRegion file).1

end Backend
