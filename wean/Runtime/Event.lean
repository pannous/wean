import Runtime.Error

/-!
What comes from outside: a file that can be read or written, a point in time. Who waits for it enters an event and leaves
the turn to others (`Task.lean`); `look` finds out what has come.
-/

namespace Runtime
open Backend.Layout

inductive Direction where
  | reading | writing
def Direction.code : Direction → Address
  | .reading => 1
  | .writing => 4

/-! An event has the next one in the list, a word that is 1 once it has come, a row as `poll` takes it (the file, what is
asked, what is so), and the time at which it has come at the latest, zero for none. A row without a file is passed over. -/
@[inline] def hasCome (event : Address) : Address := event + word 1
@[inline] def eventRow (event : Address) : Address := event + 8
@[inline] def eventTime (event : Address) : Address := event + 16
def eventBytes : Address := 24
def rowBytes : Address := 8
def noFile : Address := 0xffffffff
def forever : Wide := 0xffffffffffffffff
def nanosecondsOfMillisecond : UInt64 := 1000000

def enter (file : Address) (asked : Address) (time : UInt64) : BaseIO Address := do
  let event := (← allocate (fieldsAt.toUSize + eventBytes) 0 0).past fieldsAt
  store event (← load eventsAt)
  store (hasCome event) 0
  store (eventRow event) file
  store (eventRow event + 4) asked
  store64 (eventTime event) time
  store eventsAt event
  return event

/-- Takes an event out of the list that begins in the word at `place`. -/
partial def leave (event : Address) (place : Address := eventsAt) : BaseIO Unit := do
  let entered ← load place
  if entered != event then leave event entered else
    store place (← load event)
    release (event - fieldsAt.toUSize)

/-- What `poll` finds of one file now. -/
def isReady (file : Address) (direction : Direction) : BaseIO Bool := do
  store rowAt file
  store (rowAt + 4) direction.code
  return (← C.poll rowAt 1 0) != 0

/-- Finds out what has come; with `waits`, not before something has. -/
partial def look (waits : Bool) : BaseIO Unit := do
  let first ← load eventsAt
  let count ← countFrom first 0
  if count == 0 then return
  let room ← allocate (fieldsAt.toUSize + count * rowBytes) 0 0
  let rows := room.past fieldsAt
  let time ← ask first rows 0
  let patience ← if !waits then pure 0 else if time == 0 then pure forever else do
    let now ← nanoseconds .steady
    pure (if time <= now then 0 else (time - now + nanosecondsOfMillisecond - 1) / nanosecondsOfMillisecond)
  discard <| C.poll rows count.toUInt64 patience
  let some_ ← answer first rows (← nanoseconds .steady) false
  release room
  if waits && !some_ then look waits
where
  countFrom (event count : Address) : BaseIO Address := do
    if event == 0 then return count else countFrom (← load event) (count + 1)
  /-- Fills the rows and gives the earliest time. -/
  ask (event row : Address) (earliest : UInt64) : BaseIO UInt64 := do
    if event == 0 then return earliest
    store64 row (← load64 (eventRow event))
    let time ← load64 (eventTime event)
    ask (← load event) (row + rowBytes) (if time != 0 && (earliest == 0 || time < earliest) then time else earliest)
  answer (event row : Address) (now : UInt64) (found : Bool) : BaseIO Bool := do
    if event == 0 then return found
    let time ← load64 (eventTime event)
    let come := (← load16 (row + 6)) != 0 || (time != 0 && time <= now)
    if come then store (hasCome event) 1
    answer (← load event) (row + rowBytes) now (found || come)

end Runtime
