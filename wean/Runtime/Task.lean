import Runtime.Array

/-!
References, thunks, tasks and promises, and the locks.
-/

namespace Runtime
open Backend.Layout

/-- The value of a reference, a thunk or a task; zero while there is none. -/
@[inline] def held (x : Address) : Address := x.past fieldsAt
/-- What a thunk computes, and what waits for a task. -/
@[inline] def later (x : Address) : Address := held x + wordBytes.toUSize

def newHolder (tag : Tag) (value : Address) : BaseIO Address := do
  let x ← allocate (fieldsAt.toUSize + word 2) 0 tag.code.toUSize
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
def referencesShare (a b : Address) : BaseIO Bool := return (← load (held a)) == (← load (held b))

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

There is one thread. A task waits in the queue until somebody needs a value that is not there: then the tasks of the queue
run, on top of the one who waits. The oldest runs first, for a task knows only older ones: one on top of the task whose
value it needs would wait for ever. What makes the value of a task is a use of another's value: it lies in that other task
until the value is there, then in the queue. -/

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

def newTask (value : Address) : BaseIO Address := do
  let x ← allocate (fieldsAt.toUSize + word 5) 0 Tag.task.code.toUSize
  store (held x) value
  store (later x) 0
  store (source x) 0
  store (isCanceledAt x) 0
  let made ← load tasksMadeAt
  store (agePlace x) made
  store tasksMadeAt (made + 1)
  return x

@[export lean_task_pure] def taskOf (value : Address) : BaseIO Address := newTask value

@[inline] def hasValue (task : Address) : BaseIO Bool := return (← load (held task)) != 0

/-! A use: a constructor of its kind with the function, the task that gets the result, the next use of the same list, and
the value once that is there; behind them, whether it runs as soon as the value is there. -/
@[inline] def functionOf (use : Address) : BaseIO Address := fieldOf use 0
@[inline] def targetOf (use : Address) : BaseIO Address := fieldOf use 1
@[inline] def nextPlace (use : Address) : Address := fieldPlace use 2
@[inline] def valuePlace (use : Address) : Address := fieldPlace use 3
@[inline] def atOncePlace (use : Address) : Address := fieldPlace use 4

/-- Takes the function and the target. -/
def newUse (use : Use) (function target : Address) (atOnce : Bool) : BaseIO Address := do
  let x ← newConstructor use.code 4 4
  store (x.past fieldsAt) function
  store (fieldPlace x 1) target
  store (nextPlace x) nothing
  store (valuePlace x) nothing
  store (atOncePlace x) (if atOnce then 1 else 0)
  return x

def ageOf (use : Address) : BaseIO Address := do load (agePlace (← targetOf use))

/-- Puts a use into the queue, which begins at `queueAt` with the oldest target. -/
partial def enqueue (use : Address) : BaseIO Unit := do
  before (← ageOf use) queueAt
where
  before (age place : Address) : BaseIO Unit := do
    let other ← load place
    if !isSmall other && other != 0 && (← ageOf other) <= age then return ← before age (nextPlace other)
    store (nextPlace use) other
    store place use

/-- Takes the first use out of the queue that is for `target`, or the first of all if that is zero; zero if there is none. -/
partial def dequeue (target : Address) : BaseIO Address := do
  from_ queueAt
where
  from_ (place : Address) : BaseIO Address := do
    let use ← load place
    if use == 0 || isSmall use then return 0
    if target != 0 && (← targetOf use) != target then return ← from_ (nextPlace use)
    store place (← load (nextPlace use))
    store (nextPlace use) nothing
    return use

/-- Lets a use wait for a task that has no value; takes the use. -/
def waitFor (task use : Address) : BaseIO Unit := do
  let others ← load (later task)
  store (source (← targetOf use)) task
  store (nextPlace use) (if others == 0 then nothing else others)
  store (later task) use

/-- What a program sets for the task that runs: its streams. A new one begins with none. -/
def withOwnState (task : Address) (act : BaseIO Address) : BaseIO Address := do
  let before ← load currentAt
  let (input, output, errors) := (← load streamsAt, ← load (streamsAt + word 1), ← load (streamsAt + word 2))
  setState task 0 0 0
  let result ← act
  for stream in [← load streamsAt, ← load (streamsAt + word 1), ← load (streamsAt + word 2)] do
    if stream != 0 then drop stream
  setState before input output errors
  return result
where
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
  if (← load (atOncePlace use)) != 0 then runUse use else enqueue use
  wake next value canceled

/-- Makes the value of a use's target; takes the use. -/
partial def runUse (use : Address) : BaseIO Unit := do
  let (function, target, value) := (← functionOf use, ← targetOf use, ← load (valuePlace use))
  let kind ← tagOf use
  release use
  if isPure kind && (← isExclusive target) && (← load (later target)) == 0 then
    drop function
    dropValue value
    drop target
    return
  if kind == Use.same.code then giveValue target value else
  let result ← withOwnState target do
    if kind == Use.run.code then runAction function
    else if isPure kind then applyOne function value
    else applyAndRun function value
  if givesTask kind then follow result (← newUse .same nothing target true) else
    giveValue target result
    drop target

/-- Lets a use have the value of a task, now or once it is there; takes both. -/
partial def follow (task use : Address) : BaseIO Unit := do
  let value ← load (held task)
  if value == 0 then waitFor task use else
    keepValue value
    store (valuePlace use) value
    if (← load (atOncePlace use)) != 0 then runUse use else enqueue use
  drop task

end

/-- A promise that nobody can keep gives `none`. -/
def giveUp (promise : Address) : BaseIO Unit := do
  let task ← load (promise.past fieldsAt)
  release promise
  if !(← hasValue task) then giveValue task nothing
  drop task

/-- Runs one of the tasks that can run, if there is any. -/
def step : BaseIO Bool := do
  let promise ← takeAbandoned
  if promise != 0 then
    giveUp promise
    return true
  let use ← dequeue 0
  if use == 0 then return false
  runUse use
  return true
where
  takeAbandoned : BaseIO Address := do
    let promise ← load abandonedAt.toUSize
    if promise != 0 then store abandonedAt.toUSize (← load promise)
    return promise

/-- Nobody else runs, so what is waited for would never come. -/
def deadlock : BaseIO Unit := do
  complain "deadlock: the program waits for a value that nobody will give"
  discard trap

def stepOrStop : BaseIO Unit := do
  unless ← step do deadlock

partial def sourceOf (task : Address) : BaseIO Address := do
  let other ← load (source task)
  if other == 0 then return task else sourceOf other

/-- Runs tasks until this one has its value; the one that it depends on comes first. -/
partial def waitUntil (task : Address) : BaseIO Unit := do
  if ← hasValue task then return
  let use ← dequeue (← sourceOf task)
  if use == 0 then stepOrStop else runUse use
  waitUntil task

/-- At the end of the program: what is still in the queue runs. -/
@[export wean_finish_tasks]
partial def finishTasks : BaseIO Unit := do
  if ← step then finishTasks

/-- A task for what a use makes of another's value; takes all. Before the program runs there is no queue. -/
def newTaskOf (use : Use) (function task priority : Address) (atOnce : Bool) : BaseIO Address := do
  dropValue priority
  let target ← newTask 0
  keep target
  let atOnce := atOnce || (← load runningAt) == 0
  let use ← newUse use function target atOnce
  if task != 0 then follow task use else if atOnce then runUse use else enqueue use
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
  stepOrStop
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
def taskState (task : Address) : BaseIO UInt8 := return if ← hasValue task then 2 else 0

/-- Who sleeps leaves the time to another. -/
@[export lean_dbg_sleep]
def sleepFirst (_ : UInt32) (closure : Address) : BaseIO Address := do
  discard step
  applyOne closure nothing

/-! ## Promises: objects that hold a task whose value is an option -/

@[export lean_io_promise_new] def newPromise : BaseIO Address := do
  let x ← allocate (fieldsAt.toUSize + word 1) 0 Tag.promise.code.toUSize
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

/-! ## Locks: who waits for one lets other tasks run

A lock counts how often it is held, below the readers' part of a shared one. -/

def newLock : BaseIO Address := boxSize 0

@[inline] def lockCount (lock : Address) : Address := lock.past fieldsAt
@[inline] def writing : Address := 0x10000

/-- Adds `step` if the lock's state is one of `free` to `most`. -/
@[inline] def tryStep (lock most step : Address) : BaseIO Bool := do
  let count ← load (lockCount lock)
  if count > most then return false
  store (lockCount lock) (count + step)
  return true

partial def waitStep (lock most step : Address) : BaseIO Unit := do
  unless ← tryStep lock most step do
    stepOrStop
    waitStep lock most step

@[inline] def stepBack (lock step : Address) : BaseIO Unit := do
  store (lockCount lock) ((← load (lockCount lock)) - step)

@[export lean_io_basemutex_new] def newMutex : BaseIO Address := newLock
@[export lean_io_basemutex_lock] def mutexLock (x : Address) : BaseIO Unit := waitStep x 0 1
@[export lean_io_basemutex_try_lock] def mutexTryLock (x : Address) : BaseIO Bool := tryStep x 0 1
@[export lean_io_basemutex_unlock] def mutexUnlock (x : Address) : BaseIO Unit := stepBack x 1

@[export lean_io_baserecmutex_new] def newRecursiveMutex : BaseIO Address := newLock
@[export lean_io_baserecmutex_lock] def recursiveLock (x : Address) : BaseIO Unit := waitStep x refused 1
@[export lean_io_baserecmutex_try_lock] def recursiveTryLock (x : Address) : BaseIO Bool := tryStep x refused 1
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
partial def conditionWait (condition mutex : Address) : BaseIO Unit := do
  mutexUnlock mutex
  untilNotified (← load (lockCount condition))
  mutexLock mutex
where
  untilNotified (before : Address) : BaseIO Unit := do
    if (← load (lockCount condition)) == before then
      stepOrStop
      untilNotified before

def notify (condition : Address) : BaseIO Unit := do
  store (lockCount condition) ((← load (lockCount condition)) + 1)
@[export lean_io_condvar_notify_one] def notifyOne (condition : Address) : BaseIO Unit := notify condition
@[export lean_io_condvar_notify_all] def notifyAll (condition : Address) : BaseIO Unit := notify condition

end Runtime
