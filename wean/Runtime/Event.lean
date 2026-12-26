import wean.Runtime.Error

/-!
What comes from outside: a file that can be read or written, a point in time. Who waits for it enters an event and leaves
the turn to others (`Task.lean`), or leaves an action to begin when it comes; `look` finds out what has come.
-/

namespace Runtime
open Backend.Layout

inductive Direction where
  | reading | writing
def Direction.code : Direction → UInt32
  | .reading => 1
  | .writing => 4

/-! An event has the next one in the list, a word that is 1 once it has come, a row as `poll` takes it (the file, what is
asked, what is so), the time at which it has come at the latest, and an action to begin then, zero for none. The list goes
by the times. A row without a file is passed over. -/
@[inline] def hasCome (event : Address) : Address := event + word 1
@[inline] def eventRow (event : Address) : Address := event + by_width 8 16
@[inline] def eventTime (event : Address) : Address := event + by_width 16 24
@[inline] def eventAction (event : Address) : Address := event + by_width 24 32
def eventBytes : Address := by_width 32 40
def rowBytes : Address := 8
def noFile : UInt32 := 0xffffffff
def forever : Wide := 0xffffffffffffffff
def nanosecondsOfMillisecond : UInt64 := 1000000

/-- The time so many milliseconds from now, at most `forever`. -/
def timeIn (milliseconds : UInt64) : BaseIO UInt64 := do
  let now ← nanoseconds .steady
  return if milliseconds < (forever - now) / nanosecondsOfMillisecond then now + milliseconds * nanosecondsOfMillisecond
    else forever

/-- Takes the action. -/
partial def enter (file asked : UInt32) (time : UInt64) (action : Address := 0) : BaseIO Address := do
  let event := (← allocate (fieldsAt.toAddress + eventBytes) 0 0).past fieldsAt
  store (hasCome event) 0
  store32 (eventRow event) file
  store32 (eventRow event + 4) asked
  store64 (eventTime event) time
  store (eventAction event) action
  insert event eventsAt
  return event
where
  insert (event place : Address) : BaseIO Unit := do
    let other ← load place
    if other != 0 && (← load64 (eventTime other)) <= time then insert event other else
      store event other
      store place event

/-- Takes an event out of the list that begins in the word at `place`, with an action that has not begun. -/
partial def leave (event : Address) (place : Address := eventsAt) : BaseIO Unit := do
  let entered ← load place
  if entered != event then leave event entered else
    store place (← load event)
    let action ← load (eventAction event)
    release (event - fieldsAt.toAddress)
    if action != 0 then dropValue action

/-- What `poll` finds of one file now. -/
def isReady (file : UInt32) (direction : Direction) : BaseIO Bool := do
  store32 rowAt file
  store32 (rowAt + 4) direction.code
  return (← C.poll rowAt 1 0) != 0

/-- Finds out what has come, and gives the actions of that to `start`; with `waits`, not before something has. -/
partial def look (waits : Bool) (start : Address → BaseIO Unit) : BaseIO Unit := do
  let first ← load eventsAt
  let count ← countFrom first 0
  if count == 0 then return
  let room ← allocate (fieldsAt.toAddress + count * rowBytes) 0 0
  let rows := room.past fieldsAt
  let time ← ask first rows forever
  let patience ← if !waits then pure 0 else if time == forever then pure forever else do
    let now ← nanoseconds .steady
    pure (if time <= now then 0 else (time - now + nanosecondsOfMillisecond - 1) / nanosecondsOfMillisecond)
  discard <| C.poll rows count.toUInt64 patience
  let some_ ← answer first rows (← nanoseconds .steady) false
  release room
  if waits && !some_ then look waits start
where
  countFrom (event count : Address) : BaseIO Address := do
    if event == 0 then return count else countFrom (← load event) (count + 1)
  /-- Fills the rows, that of an event which has come with no file, and gives the earliest time. -/
  ask (event row : Address) (earliest : UInt64) : BaseIO UInt64 := do
    if event == 0 then return earliest
    let waiting := (← load (hasCome event)) == 0
    store32 row (← if waiting then load32 (eventRow event) else pure noFile)
    store32 (row + 4) (← load32 (eventRow event + 4))
    ask (← load event) (row + rowBytes) (← if waiting then do pure (min earliest (← load64 (eventTime event))) else pure earliest)
  answer (event row : Address) (now : UInt64) (found : Bool) : BaseIO Bool := do
    if event == 0 then return found
    let next ← load event
    let comes := (← load (hasCome event)) == 0 && ((← load16 (row + 6)) != 0 || (← load64 (eventTime event)) <= now)
    if comes then
      store (hasCome event) 1
      let action ← load (eventAction event)
      store (eventAction event) 0
      if action != 0 then start action
    answer next (row + rowBytes) now (found || comes)

end Runtime
