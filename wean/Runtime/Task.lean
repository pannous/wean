import wean.Runtime.Array
import wean.Runtime.Event

/-!
References, thunks, tasks and promises, and the locks.
-/

namespace Runtime
open Backend.Layout

/-- The value of a reference, a thunk or a task; zero while there is none. -/
@[inline] def held (x : Address) : Address := x.past fieldsAt
/-- What a thunk computes, and what waits for a task. -/
@[inline] def later (x : Address) : Address := held x + wordBytes.toAddress

def newHolder (tag : Tag) (value : Address) : BaseIO Address := do
  let x ← allocate (fieldsAt.toAddress + word 2) 0 tag.code.toAddress
  store (held x) value
  store (later x) 0
  return x

/-! ## References -/

@[export lean_st_mk_ref] def newReference (value : Address) : BaseIO Address := newHolder .reference value
@[export lean_st_ref_get] def referenceGet (x : Address) : BaseIO Address := loadKept (held x)

@[export lean_st_ref_swap]
def referenceSwap (x value : Address) : BaseIO Address := do
  let before ← load (held x)
  store (held x) value
  return before

/-- Leaves the reference empty until it is set again. -/
@[export lean_st_ref_take] def referenceTake (x : Address) : BaseIO Address := referenceSwap x 0

@[export lean_st_ref_set]
def referenceSet (x value : Address) : BaseIO Unit := do
  let before ← referenceSwap x value
  if before != 0 then dropValue before

@[export lean_st_ref_ptr_eq]
def isSameReference (a b : Address) : Bool := a == b

/-! ## Thunks -/

@[export lean_thunk_pure] def thunkOf (value : Address) : BaseIO Address := newHolder .thunk value

@[export lean_mk_thunk]
def newThunk (closure : Address) : BaseIO Address := do
  let x ← newHolder .thunk 0
  store (later x) closure
  return x

@[export lean_thunk_get_own]
def thunkGet (x : Address) : BaseIO Address := do
  if (← load (held x)) == 0 then
    let closure ← load (later x)
    if closure == 0 then stopWith "a thunk needs its own value"
    store (later x) 0
    store (held x) (← applyOne closure nothing)
  loadKept (held x)

/-! ## Tasks

One runs at a time. A task waits in the queue, the oldest first, until somebody needs a value that is not there. A task that
waits for something outside, a process it began or a point in time, lets others begin, but not more than Lean has threads
for (`lean/src/runtime/object.cpp`): so many as the machine has processors or the variable `LEAN_NUM_THREADS` says. One that
waits for another task is not counted meanwhile, and those of a priority above all others have threads of their own. What
makes the value of a task is a use of another's value: it lies in that other task until the value is there, then in the
queue. -/

inductive Use where
  /-- The function's result is the value. -/
  | map
  /-- The function's result is an action that gives the value. -/
  | mapAction
  /-- The function's result is a task with the value. -/
  | bind
  | bindAction
  /-- The function is an action that gives the value, and uses none. -/
  | run
  /-- The value itself. -/
  | same

@[inline] def Use.code : Use → Address
  | .map => 0 | .mapAction => 1 | .bind => 2 | .bindAction => 3 | .run => 4 | .same => 5

/-- What gives the result as a task. -/
def givesTask (use : Address) : Bool := use == Use.bind.code || use == Use.bindAction.code
/-- What is done only for its value, so not at all if nobody can ask for that. -/
def isPure (use : Address) : Bool := use == Use.map.code || use == Use.bind.code

/-- The task whose value this one waits for, which is alive as long as it can come; zero if there is none. -/
@[inline] def source (task : Address) : Address := held task + word 2
@[inline] def isCanceledAt (task : Address) : Address := held task + word 3
/-- How many tasks were made before. -/
@[inline] def agePlace (task : Address) : Address := held task + word 4
/-- Whether its function has still to begin. What a promise holds has none, so it counts as running. -/
@[inline] def isWaitingAt (task : Address) : Address := held task + word 5

def newTask (value : Address) : BaseIO Address := do
  let x ← allocate (fieldsAt.toAddress + word 6) 0 Tag.task.code.toAddress
  store (held x) value
  store (later x) 0
  store (source x) 0
  store (isCanceledAt x) 0
  store (isWaitingAt x) 0
  let made ← load tasksMadeAt
  store (agePlace x) made
  store tasksMadeAt (made + 1)
  return x

@[export lean_task_pure] def taskOf (value : Address) : BaseIO Address := newTask value

@[inline] def hasValue (task : Address) : BaseIO Bool := return (← load (held task)) != 0

/-- When the use of a value runs that is there. -/
inductive Turn where
  /-- When its turn comes in the queue, if there are not too many tasks at once. -/
  | limited
  /-- When its turn comes, however many there are. -/
  | unlimited
  /-- At once, as a part of who gives the value. -/
  | atOnce

@[inline] def Turn.code : Turn → Address
  | .limited => 0 | .unlimited => 1 | .atOnce => 2

/-- The highest priority of a task that has no thread of its own (`LEAN_MAX_PRIO`). -/
def mostPriority : Address := 8

/-! A use: a constructor of its kind with the function, the task that gets the result, the next use of the same list, and
the value once that is there; behind them its turn. -/
@[inline] def functionOf (use : Address) : BaseIO Address := fieldOf use 0
@[inline] def targetOf (use : Address) : BaseIO Address := fieldOf use 1
@[inline] def nextPlace (use : Address) : Address := fieldPlace use 2
@[inline] def valuePlace (use : Address) : Address := fieldPlace use 3
@[inline] def turnPlace (use : Address) : Address := fieldPlace use 4
@[inline] def hasTurn (use : Address) (turn : Turn) : BaseIO Bool := return (← load (turnPlace use)) == turn.code

/-- Takes the function and the target. -/
def newUse (use : Use) (function target : Address) (turn : Turn) : BaseIO Address := do
  let x ← newConstructor use.code 4 4
  store (x.past fieldsAt) function
  store (fieldPlace x 1) target
  store (nextPlace x) nothing
  store (valuePlace x) nothing
  store (turnPlace x) turn.code
  return x

/-- Whether a list of uses ends here. -/
@[inline] def isEnd (use : Address) : Bool := use == 0 || isSmall use

def ageOf (use : Address) : BaseIO Address := do load (agePlace (← targetOf use))

/-- Puts a use into the queue, which begins at `queueAt` with the oldest target. -/
partial def enqueue (use : Address) : BaseIO Unit := do
  before (← ageOf use) queueAt
where
  before (age place : Address) : BaseIO Unit := do
    let other ← load place
    unless isEnd other do
      if (← ageOf other) <= age then return ← before age (nextPlace other)
    store (nextPlace use) other
    store place use

/-- How many tasks may be at work at once. -/
def mostBusy : BaseIO Address := do
  let known ← load mostBusyAt
  if known != 0 then return known
  let said ← placed "LEAN_NUM_THREADS" fun name => C.getenv (textBytes name)
  let number : UInt32 ← if said == 0 then processors else C.atoi said
  let most := max 1 number.toAddress
  store mostBusyAt most
  return most

/-- Takes the first use out of the queue that is for `target`, or the first that may begin if that is zero; zero if there is
none. -/
partial def dequeue (target : Address) : BaseIO Address := do
  let anyMay := target != 0 || (← load busyAt) < (← mostBusy)
  from_ anyMay queueAt
where
  from_ (anyMay : Bool) (place : Address) : BaseIO Address := do
    let use ← load place
    if isEnd use then return 0
    let isIt ← if target != 0 then pure ((← targetOf use) == target) else pure anyMay <||> hasTurn use .unlimited
    if !isIt then return ← from_ anyMay (nextPlace use)
    store place (← load (nextPlace use))
    store (nextPlace use) nothing
    return use

/-- Lets a use wait for a task that has no value; takes the use. -/
def waitFor (task use : Address) : BaseIO Unit := do
  let others ← load (later task)
  store (source (← targetOf use)) task
  store (nextPlace use) (if others == 0 then nothing else others)
  store (later task) use

/-- What a program sets for the task that runs: its streams. A new one begins with none. Its work is not the work of
who waits for it: its heartbeats, the kernel's too, begin at 0, unless it runs `atOnce`, as a part of the one that calls it. -/
def withOwnState (task : Address) (atOnce : Bool) (act : BaseIO Address) : BaseIO Address := do
  let before ← load currentAt
  let (input, output, errors) := (← load streamsAt, ← load (streamsAt + word 1), ← load (streamsAt + word 2))
  let (heartbeats, kernelSteps) := (← load64 heartbeatsAt.toAddress, ← load64 kernelStepsAt.toAddress)
  let measured ← load measuredAt
  measure 0
  setState task 0 0 0
  unless atOnce do setWork 0 0
  let result ← act
  measure measured
  unless atOnce do setWork heartbeats kernelSteps
  for stream in [← load streamsAt, ← load (streamsAt + word 1), ← load (streamsAt + word 2)] do
    if stream != 0 then drop stream
  setState before input output errors
  return result
where
  setWork (heartbeats kernelSteps : UInt64) : BaseIO Unit := do
    store64 heartbeatsAt.toAddress heartbeats
    store64 kernelStepsAt.toAddress kernelSteps
  setState (task input output errors : Address) : BaseIO Unit := do
    store currentAt task
    store streamsAt input
    store (streamsAt + word 1) output
    store (streamsAt + word 2) errors

mutual

/-- Gives a task its value, which it takes. -/
partial def giveValue (task value : Address) : BaseIO Unit := do
  let uses ← load (later task)
  store (held task) value
  store givenAt ((← load givenAt) + 1)
  store (later task) 0
  if uses != 0 then wake uses value (← load (isCanceledAt task))

/-- What waited for a value can run now. -/
partial def wake (use value canceled : Address) : BaseIO Unit := do
  if isSmall use then return
  let next ← load (nextPlace use)
  store (nextPlace use) nothing
  let target ← targetOf use
  store (source target) 0
  if canceled != 0 then store (isCanceledAt target) canceled
  keepValue value
  store (valuePlace use) value
  if ← hasTurn use .atOnce then runUse use else enqueue use
  wake next value canceled

/-- Makes the value of a use's target; takes the use. -/
partial def runUse (use : Address) : BaseIO Unit := do
  let (function, target, value) := (← functionOf use, ← targetOf use, ← load (valuePlace use))
  let kind ← tagOf use
  let atOnce ← hasTurn use .atOnce
  release use
  if isPure kind && (← isExclusive target) && (← load (later target)) == 0 then
    drop function
    dropValue value
    drop target
    return
  store (isWaitingAt target) 0
  if kind == Use.same.code then finish target value else
  let result ← withOwnState target atOnce do
    if kind == Use.run.code then runAction function
    else if isPure kind then applyOne function value
    else applyAndRun function value
  if givesTask kind then follow result (← newUse .same nothing target .atOnce) else finish target result
where
  finish (target value : Address) : BaseIO Unit := do
    giveValue target value
    drop target

/-- Lets a use have the value of a task, now or once it is there; takes both. -/
partial def follow (task use : Address) : BaseIO Unit := do
  let value ← load (held task)
  if value == 0 then waitFor task use else
    keepValue value
    store (valuePlace use) value
    if ← hasTurn use .atOnce then runUse use else enqueue use
  drop task

end

/-- A promise that nobody can keep gives `none`. -/
def giveUp (promise : Address) : BaseIO Unit := do
  let task ← load (promise.past fieldsAt)
  release promise
  if !(← hasValue task) then giveValue task nothing
  drop task

/-! ## Stacks

Who waits keeps its stack and leaves the turn to another (host/host.c). A stack waits until a word of the memory has
another value than one it knows; those without a task are workers, which wait at the queue until something in it may begin. -/

/-! What is known of a stack: its number, the one made before it, the word it waits for with the value that this has as
long as it waits, and then what the runtime keeps for the stack that runs. -/
@[inline] def stackBefore (stack : Address) : Address := stack + word 1
@[inline] def awaitedPlace (stack : Address) : Address := stack + word 2
@[inline] def awaitedValue (stack : Address) : Address := stack + word 3
@[inline] def ownPlace (stack : Address) : Address := stack + word 4
def ownWords : List Address :=
  let last := [measuredAt, isBusyAt]
  -- the heartbeats have 8 bytes each: two words of a narrow address
  let steps := by_width (kernelStepsAt.toAddress :: (kernelStepsAt.toAddress + word 1) :: last) (kernelStepsAt.toAddress :: last)
  let beats := by_width (heartbeatsAt.toAddress :: (heartbeatsAt.toAddress + word 1) :: steps) (heartbeatsAt.toAddress :: steps)
  currentAt :: streamsAt :: (streamsAt + word 1) :: (streamsAt + word 2) :: framesAt :: framesEndAt :: beats

/-- Enters a stack, for which nothing is kept so far. -/
def newStack : BaseIO Address := do
  let before ← load stacksAt
  let stack ← extend (word (4 + ownWords.length.toAddress))
  let made ← if before == 0 then pure 0 else do pure ((← load before) + 1)
  store stack made
  store (stackBefore stack) before
  clear (ownPlace stack) ownWords
  store stacksAt stack
  return stack
where
  clear (place : Address) : List Address → BaseIO Unit
    | [] => pure ()
    | _ :: rest => do store place 0; clear (place + word 1) rest

def stackNow : BaseIO Address := do
  let known ← load stackAt
  if known != 0 then return known
  let first ← newStack
  store stackAt first
  return first

/-- Goes on with another stack until somebody goes on with this one. -/
def goOnWith (next : Address) : BaseIO Unit := do
  let stack ← stackNow
  chargeMeasure
  put stack ownWords 0
  take next ownWords 0
  goOnMeasuring
  store stackAt next
  hostSwitch (← load next).toUInt64
where
  put (stack : Address) : List Address → Address → BaseIO Unit
    | [], _ => pure ()
    | place :: rest, index => do store (ownPlace stack + word index) (← load place); put stack rest (index + 1)
  take (stack : Address) : List Address → Address → BaseIO Unit
    | [], _ => pure ()
    | place :: rest, index => do store place (← load (ownPlace stack + word index)); take stack rest (index + 1)

/-- Puts an action into the queue that comes from outside; takes it. -/
def enqueueAction (action : Address) : BaseIO Unit := do enqueue (← newUse .run action (← newTask 0) .unlimited)

/-- Whether the queue has something that may begin. -/
partial def hasWork : BaseIO Bool := do
  let first ← load queueAt
  if isEnd first then return false
  return (← load busyAt) < (← mostBusy) || (← hasUnlimited first)
where
  hasUnlimited (use : Address) : BaseIO Bool := do
    if isEnd use then return false
    pure (← hasTurn use .unlimited) <||> do hasUnlimited (← load (nextPlace use))

/-- Another stack that can go on, with a new worker if nobody else takes what may begin; zero if there is none. -/
partial def another : BaseIO Address := do
  let hasWork ← hasWork
  let ready ← readyFrom hasWork (← stackNow) (← load stacksAt)
  if ready != 0 || !hasWork then return ready
  newStack
where
  readyFrom (hasWork : Bool) (self stack : Address) : BaseIO Address := do
    if stack == 0 then return 0
    if stack != self then
      let place ← load (awaitedPlace stack)
      let canGoOn ← if place == queueAt then pure hasWork else pure ((← load place) != (← load (awaitedValue stack)))
      if canGoOn then return stack
    readyFrom hasWork self (← load (stackBefore stack))

/-- Finds out what has come from outside so far. -/
def lookOutside : BaseIO Unit := look false enqueueAction

/-- Leaves the turn to another stack that can go on; if there is none, waits for something from outside. Gives whether
there was either. What has come so far has been looked at, and is not what this stack waits for. -/
def leaveTurn (place value : Address) : BaseIO Bool := do
  let stack ← stackNow
  store (awaitedPlace stack) place
  store (awaitedValue stack) value
  let next ← another
  if next != 0 then
    goOnWith next
    return true
  if (← load eventsAt) == 0 then return false
  look true enqueueAction
  return true

/-- Leaves the turn once to each who can go on. -/
def letOthers : BaseIO Bool := do
  lookOutside
  -- its own number and one more is a word that never has the value
  let stack ← stackNow
  leaveTurn stack ((← load stack) + 1)

/-- Nobody else can go on, so what is waited for would never come. -/
def deadlock : BaseIO Unit := do
  complain "deadlock: the program waits for a value that nobody will give"
  discard trap

/-- Whether there was a promise that nobody can keep. -/
def giveUpAbandoned : BaseIO Bool := do
  let promise ← load abandonedAt.toAddress
  if promise == 0 then return false
  store abandonedAt.toAddress (longPlace (← load32 promise))
  giveUp promise
  return true

/-- Lets others go on, of whom one may give the word at `place` another value than `value`. -/
def waitOnce (place value : Address) : BaseIO Unit := do
  unless ← giveUpAbandoned <||> leaveTurn place value do deadlock

/-- Waits until the word at `place` is no longer `value`. -/
partial def waitWhile (place value : Address) : BaseIO Unit := do
  if (← load place) != value then return
  lookOutside
  if (← load place) != value then return
  waitOnce place value
  waitWhile place value

/-- Waits for an event that is entered, and takes it out. -/
def waitForEvent (event : Address) : BaseIO Unit := do
  waitWhile (hasCome event) 0
  leave event

/-- Waits until reading or writing a file does not have to. -/
def waitUntilReady (file : UInt32) (direction : Direction) : BaseIO Unit := do
  unless ← isReady file direction do waitForEvent (← enter file direction.code forever)

def sleep (milliseconds : UInt64) : BaseIO Unit := do
  waitForEvent (← enter noFile 0 (← timeIn milliseconds))

/-- What is asked again and again, since nothing tells when to ask; the pauses grow up to `longestPause`. -/
@[specialize] partial def askUntil (asked : IO (Option α)) (pause : UInt64 := 1) : IO α := do
  if let some answer ← asked then return answer
  sleep pause
  askUntil asked (min longestPause (2 * pause))
where longestPause : UInt64 := 16

@[inline] def countBusy (change : Address) : BaseIO Unit := do store busyAt ((← load busyAt) + change)

/-- What a stack beside the first does. -/
@[export wean_worker]
partial def worker : BaseIO Unit := do
  lookOutside
  let use ← dequeue 0
  if use == 0 then waitOnce queueAt 0
  else if ← hasTurn use .limited then
    store isBusyAt 1
    countBusy 1
    runUse use
    countBusy (0 - 1)
    store isBusyAt 0
  else runUse use
  worker

partial def sourceOf (task : Address) : BaseIO Address := do
  let other ← load (source task)
  if other == 0 then return task else sourceOf other

/-- What the task depends on runs right here if it is in the queue, for it can never need the one who waits. -/
partial def waitUntil (task : Address) : BaseIO Unit := do
  if ← hasValue task then return
  let use ← dequeue (← sourceOf task)
  if use == 0 then
    let counted ← load isBusyAt
    countBusy (0 - counted)
    waitWhile (held task) 0
    countBusy counted
  else runUse use
  waitUntil task

/-- Whether a task is in the queue, or began on another stack and waits there. -/
partial def isAtWork : BaseIO Bool := do
  let queue ← load queueAt
  if !isEnd queue then return true
  waitsFrom (← stackNow) (← load stacksAt)
where
  waitsFrom (self stack : Address) : BaseIO Bool := do
    if stack == 0 then return false
    if stack != self && (← load (awaitedPlace stack)) != queueAt then return true
    waitsFrom self (← load (stackBefore stack))

/-- At the end of the program: all that can still run does, however much at once. What only comes from outside begins nothing
any more. -/
@[export wean_finish_tasks]
partial def finishTasks : BaseIO Unit := do
  store mostBusyAt refused
  if ← giveUpAbandoned <||> (isAtWork <&&> letOthers) then finishTasks

/-- A task for what a use makes of another's value; takes all. Before the program runs there is no queue. -/
def newTaskOf (use : Use) (function task priority : Address) (atOnce : Bool) : BaseIO Address := do
  let turn := if atOnce || (← load runningAt) == 0 then .atOnce
    else if isSmall priority && smallValue priority <= mostPriority then .limited else .unlimited
  dropValue priority
  let target ← newTask 0
  store (isWaitingAt target) 1
  keep target
  let use ← newUse use function target turn
  if task != 0 then follow task use else if ← hasTurn use .atOnce then runUse use else enqueue use
  return target

@[export lean_task_spawn]
def taskSpawn (closure priority : Address) : BaseIO Address := newTaskOf .map closure 0 priority false
@[export lean_io_as_task]
def taskOfAction (action priority : Address) : BaseIO Address := newTaskOf .run action 0 priority false
@[export lean_task_map]
def taskMap (function task priority : Address) (sync : Bool) : BaseIO Address := newTaskOf .map function task priority sync
@[export lean_task_bind]
def taskBind (task function priority : Address) (sync : Bool) : BaseIO Address := newTaskOf .bind function task priority sync
@[export lean_io_map_task]
def taskMapAction (function task priority : Address) (sync : Bool) : BaseIO Address :=
  newTaskOf .mapAction function task priority sync
@[export lean_io_bind_task]
def taskBindAction (task function priority : Address) (sync : Bool) : BaseIO Address :=
  newTaskOf .bindAction function task priority sync

@[export lean_task_get_own]
def taskGet (task : Address) : BaseIO Address := do
  waitUntil task
  let value ← loadKept (held task)
  drop task
  return value

@[export lean_io_wait] def taskWait (task : Address) : BaseIO Address := taskGet task

/-- The value of the first task that has one. -/
@[export lean_io_wait_any]
partial def waitAny (tasks : Address) : BaseIO Address := do
  let value ← firstValue tasks
  if value != 0 then return value
  waitWhile givenAt (← load givenAt)
  waitAny tasks
where
  firstValue (tasks : Address) : BaseIO Address := do
    if isSmall tasks then return 0
    let task ← fieldOf tasks 0
    if ← hasValue task then return ← loadKept (held task)
    firstValue (← fieldOf tasks 1)

@[export lean_io_cancel] def taskCancel (task : Address) : BaseIO Unit := do
  unless ← hasValue task do store (isCanceledAt task) 1

@[export lean_io_check_canceled] def isCanceled : BaseIO Bool := do
  let task ← load currentAt
  return task != 0 && (← load (isCanceledAt task)) != 0

/-- As `IO.TaskState` counts them: 0 waits, 2 has its value. -/
@[export lean_io_get_task_state]
def taskState (task : Address) : BaseIO UInt8 := do
  if ← hasValue task then return 2
  return if (← load (isWaitingAt task)) != 0 then 0 else 1

@[export lean_dbg_sleep]
def sleepFirst (milliseconds : UInt32) (closure : Address) : BaseIO Address := do
  sleep milliseconds.toUInt64
  applyOne closure nothing

/-! ## Promises: objects that hold a task whose value is an option -/

@[export lean_io_promise_new] def newPromise : BaseIO Address := do
  let x ← allocate (fieldsAt.toAddress + word 1) 0 Tag.promise.code.toAddress
  store (x.past fieldsAt) (← newTask 0)
  return x

@[export lean_io_promise_resolve]
def promiseResolve (value promise : Address) : BaseIO Unit := do
  let task ← load (promise.past fieldsAt)
  if ← hasValue task then dropValue value else giveValue task (← newWith 1 value)

@[export lean_io_promise_result_opt]
def promiseResult (promise : Address) : BaseIO Address := loadKept (promise.past fieldsAt)

@[export lean_option_get_or_block]
def optionGetOrBlock (option : Address) : BaseIO Address := do
  if isSmall option then deadlock
  let value ← loadKept (option.past fieldsAt)
  drop option
  return value

/-! ## Locks

A lock counts how often it is held, below the readers' part of a shared one; a recursive one also knows by whom. -/

def newLock : BaseIO Address := do
  let lock ← newConstructor 0 0 (word 2)
  store (fieldPlace lock 0) 0
  store (fieldPlace lock 1) 0
  return lock

/-- Each task counts as a thread, the program itself as the first. -/
def threadNumber : BaseIO Address := do
  let task ← load currentAt
  if task == 0 then return 1
  return (← load (agePlace task)) + 2

@[inline] def lockCount (lock : Address) : Address := fieldPlace lock 0
@[inline] def lockOwner (lock : Address) : Address := fieldPlace lock 1
@[inline] def writing : Address := 0x10000

/-- Adds `step` if the lock's state is one of `free` to `most`. -/
@[inline] def tryStep (lock most step : Address) : BaseIO Bool := do
  let count ← load (lockCount lock)
  if count > most then return false
  store (lockCount lock) (count + step)
  return true

partial def waitStep (lock most step : Address) : BaseIO Unit := do
  unless ← tryStep lock most step do
    waitWhile (lockCount lock) (← load (lockCount lock))
    waitStep lock most step

@[inline] def stepBack (lock step : Address) : BaseIO Unit := do
  store (lockCount lock) ((← load (lockCount lock)) - step)

@[export lean_io_basemutex_new] def newMutex : BaseIO Address := newLock
@[export lean_io_basemutex_lock] def mutexLock (x : Address) : BaseIO Unit := waitStep x 0 1
@[export lean_io_basemutex_try_lock] def mutexTryLock (x : Address) : BaseIO Bool := tryStep x 0 1
@[export lean_io_basemutex_unlock] def mutexUnlock (x : Address) : BaseIO Unit := stepBack x 1

@[export lean_io_baserecmutex_new] def newRecursiveMutex : BaseIO Address := newLock
@[export lean_io_baserecmutex_try_lock]
def recursiveTryLock (x : Address) : BaseIO Bool := do
  let self ← threadNumber
  let most := if (← load (lockOwner x)) == self then refused else 0
  if ← tryStep x most 1 then
    store (lockOwner x) self
    return true
  return false
@[export lean_io_baserecmutex_lock] partial def recursiveLock (x : Address) : BaseIO Unit := do
  unless ← recursiveTryLock x do
    waitWhile (lockCount x) (← load (lockCount x))
    recursiveLock x
@[export lean_io_baserecmutex_unlock] def recursiveUnlock (x : Address) : BaseIO Unit := stepBack x 1

@[export lean_io_basesharedmutex_new] def newSharedMutex : BaseIO Address := newLock
@[export lean_io_basesharedmutex_read] def sharedRead (x : Address) : BaseIO Unit := waitStep x (writing - 1) 1
@[export lean_io_basesharedmutex_try_read] def sharedTryRead (x : Address) : BaseIO Bool := tryStep x (writing - 1) 1
@[export lean_io_basesharedmutex_unlock_read] def sharedUnlockRead (x : Address) : BaseIO Unit := stepBack x 1
@[export lean_io_basesharedmutex_write] def sharedWrite (x : Address) : BaseIO Unit := waitStep x 0 writing
@[export lean_io_basesharedmutex_try_write] def sharedTryWrite (x : Address) : BaseIO Bool := tryStep x 0 writing
@[export lean_io_basesharedmutex_unlock_write] def sharedUnlockWrite (x : Address) : BaseIO Unit := stepBack x writing

/-! A condition counts how often it was notified. -/

@[export lean_io_condvar_new] def newCondition : BaseIO Address := newLock

@[export lean_io_condvar_wait]
def conditionWait (condition mutex : Address) : BaseIO Unit := do
  mutexUnlock mutex
  waitWhile (lockCount condition) (← load (lockCount condition))
  mutexLock mutex

def notify (condition : Address) : BaseIO Unit := do
  store (lockCount condition) ((← load (lockCount condition)) + 1)
@[export lean_io_condvar_notify_one] def notifyOne (condition : Address) : BaseIO Unit := notify condition
@[export lean_io_condvar_notify_all] def notifyAll (condition : Address) : BaseIO Unit := notify condition

end Runtime
