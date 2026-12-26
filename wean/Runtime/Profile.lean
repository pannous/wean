import wean.Runtime.Terms.Shared
import Lean.Util.Profile
import Std.Data.TreeMap

/-!
How long the parts of Lean take, as the option `profiler` asks for (`library/time_task.cpp`): each category's own time,
without that of the categories measured within it or of what other stacks did meanwhile.
-/

namespace Runtime.Profile
open Lean Backend.Layout
open Runtime.Terms (lent uncounted)

/-- The nanoseconds of each category, in the order they are displayed. -/
initialize totals : IO.Ref (Std.TreeMap String Nat) ← IO.mkRef {}

/-- What is measured from now on, whose nanoseconds stand behind its header, and what was before; zero if the options do
not say so. -/
structure Measure where
  place : Address
  before : Address

def Measure.start (options : @& Options) : BaseIO Measure := do
  if !profiler.get options then return { place := 0, before := 0 }
  let before ← load measuredAt
  let place ← uncounted fun _ => allocate (fieldsAt.toAddress + 8) 0 Tag.bigNumber.code.toAddress
  store64 (place.past fieldsAt) 0
  measure (place.past fieldsAt)
  return { place, before }

def Measure.stop (measured : Measure) (category : String) (options : Options) (declaration : Name) : BaseIO Unit := do
  if measured.place == 0 then return
  measure measured.before
  let taken := (← load64 (measured.place.past fieldsAt)).toNat
  release measured.place
  uncounted fun _ => do
    totals.modify (·.alter category fun before => some (before.getD 0 + taken))
    if taken.toFloat / nanosecondsOfSecond.toNat.toFloat >= profiler.threshold.getSecs options then
      let owner := if declaration.isAnonymous then "" else s!" of {declaration}"
      report s!"{category}{owner} took {timeText taken}"

/-- Runs an action, whose time counts for a category if the options say so. It is no closure, for its owners to stay
until it has run. -/
@[inline] def measured {α : Type} (category : String) (options : Options) (declaration : Name) (act : BaseIO α) :
    BaseIO α := do
  let measured ← Measure.start options
  let result ← act
  measured.stop category options declaration
  return result

/-- The category and the options are lent. -/
@[export lean_profileit]
def profile (category options action declaration : Address) : BaseIO Address := do
  let name : Name ← valueNow declaration
  measured (← lent category) (← lent options) name (applyOne action nothing)

@[export lean_display_cumulative_profiling_times]
def display : BaseIO Unit := do
  let totals ← totals.get
  if totals.isEmpty then return
  let lines := totals.toList.map fun (category, taken) => s!"\n\t{category} {timeText taken}"
  report ("cumulative profiling times:" ++ String.join lines)

end Runtime.Profile
