import Runtime.Array

/-!
References, thunks, tasks and promises, and the locks. There is one thread: a task runs when it is made, one that needs
the value of a promise runs when that is given, and to wait for what nobody can give any more is an error.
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

What waits for a task is a list of closures' uses: a constructor of its kind with the function, the task that gets the
result, and the next in the list. -/

inductive Use where
  /-- The function's result is the value. -/
  | map
  /-- The function's result is an action that gives the value. -/
  | mapAction
  /-- The function's result is a task with the value. -/
  | bind
  | bindAction
  /-- The value itself. -/
  | same

@[inline] def Use.code : Use → Address
  | .map => 0 | .mapAction => 1 | .bind => 2 | .bindAction => 3 | .same => 4

@[export lean_task_pure] def taskOf (value : Address) : BaseIO Address := newHolder .task value

@[export lean_task_spawn]
def taskSpawn (closure priority : Address) : BaseIO Address := do
  dropValue priority
  taskOf (← applyOne closure nothing)

@[export lean_io_as_task]
def taskOfAction (action priority : Address) : BaseIO Address := do
  dropValue priority
  taskOf (← runAction action)

/-- Lets a use wait for a task; takes the function and the target. -/
def waitFor (task use function target : Address) : BaseIO Unit := do
  let x ← newConstructor use 3 0
  store (x.past fieldsAt) function
  store (fieldPlace x 1) target
  let others ← load (later task)
  store (fieldPlace x 2) (if others == 0 then nothing else others)
  store (later task) x

mutual

/-- Gives a task its value and runs what waited for it; takes the value and the list. -/
partial def giveValue (task value : Address) : BaseIO Unit := do
  store (held task) value
  let uses ← load (later task)
  store (later task) 0
  if uses != 0 then runUses uses value

partial def runUses (uses value : Address) : BaseIO Unit := do
  if isSmall uses then return
  let (function, target, others) := (← fieldOf uses 0, ← fieldOf uses 1, ← fieldOf uses 2)
  keepValue function; keepValue target; keepValue others
  let use ← tagOf uses
  drop uses
  runUses others value
  keepValue value
  useValue use function target value
  drop target

/-- Applies a use to a value, which it takes with the function, and gives the target what comes of it. -/
partial def useValue (use function target value : Address) : BaseIO Unit := do
  if use == Use.same.code then giveValue target value else
  let result ← if use == Use.map.code || use == Use.bind.code then applyOne function value else applyAndRun function value
  if use == Use.map.code || use == Use.mapAction.code then giveValue target result else
  let value ← load (held result)
  if value == 0 then
    keep target
    waitFor result Use.same.code nothing target
  else
    keepValue value
    giveValue target value
  drop result

end

/-- A task for what a use makes of another's value; takes all. -/
def follow (use : Use) (function task priority : Address) : BaseIO Address := do
  dropValue priority
  let target ← newHolder .task 0
  let value ← load (held task)
  if value == 0 then
    keep target
    waitFor task use.code function target
  else
    keepValue value
    useValue use.code function target value
  drop task
  return target

@[export lean_task_map]
def taskMap (function task priority : Address) (_ : Bool) : BaseIO Address := follow .map function task priority
@[export lean_task_bind]
def taskBind (task function priority : Address) (_ : Bool) : BaseIO Address := follow .bind function task priority
@[export lean_io_map_task]
def taskMapAction (function task priority : Address) (_ : Bool) : BaseIO Address := follow .mapAction function task priority
@[export lean_io_bind_task]
def taskBindAction (task function priority : Address) (_ : Bool) : BaseIO Address := follow .bindAction function task priority

/-- Nobody else runs, so what is waited for would never come. -/
def deadlock : BaseIO Unit := stopWith "deadlock: the program waits for a value that nobody will give"

@[export lean_task_get_own]
def taskGet (task : Address) : BaseIO Address := do
  if (← load (held task)) == 0 then deadlock
  let value ← loadKept (held task)
  drop task
  return value

@[export lean_io_wait] def taskWait (task : Address) : BaseIO Address := taskGet task

/-- The value of the first task that has one. -/
@[export lean_io_wait_any]
partial def waitAny (tasks : Address) : BaseIO Address := do
  if isSmall tasks then deadlock
  let task ← fieldOf tasks 0
  if (← load (held task)) != 0 then return ← loadKept (held task)
  waitAny (← fieldOf tasks 1)

@[export lean_io_cancel] def taskCancel (_ : Address) : BaseIO Unit := pure ()
@[export lean_io_check_canceled] def isCanceled : BaseIO Bool := return false

/-- As `IO.TaskState` counts them: 0 waits, 2 has its value. -/
@[export lean_io_get_task_state]
def taskState (task : Address) : BaseIO UInt8 := return if (← load (held task)) == 0 then 0 else 2

/-! ## Promises: tasks whose value is an option -/

@[export lean_io_promise_new] def newPromise : BaseIO Address := newHolder .task 0

@[export lean_io_promise_resolve]
def promiseResolve (value promise : Address) : BaseIO Unit := do
  if (← load (held promise)) != 0 then dropValue value else giveValue promise (← newWith 1 value)

@[export lean_io_promise_result_opt]
def promiseResult (promise : Address) : BaseIO Address := do
  keep promise
  return promise

@[export lean_option_get_or_block]
def optionGetOrBlock (option : Address) : BaseIO Address := do
  if isSmall option then deadlock
  let value ← loadKept (option.past fieldsAt)
  drop option
  return value

/-! ## Locks: one thread is never kept out by another, only by itself

A lock counts how often it is held, below the readers' part of a shared one. -/

def newLock : BaseIO Address := boxWord 0

@[inline] def lockCount (lock : Address) : Address := lock.past fieldsAt
@[inline] def writing : Address := 0x10000

/-- Adds `step` if the lock's state is one of `free` to `most`. -/
@[inline] def tryStep (lock most step : Address) : BaseIO Bool := do
  let count ← load (lockCount lock)
  if count > most then return false
  store (lockCount lock) (count + step)
  return true

@[inline] def stepOrStop (lock most step : Address) : BaseIO Unit := do
  unless ← tryStep lock most step do deadlock

@[inline] def stepBack (lock step : Address) : BaseIO Unit := do
  store (lockCount lock) ((← load (lockCount lock)) - step)

@[export lean_io_basemutex_new] def newMutex : BaseIO Address := newLock
@[export lean_io_basemutex_lock] def mutexLock (x : Address) : BaseIO Unit := stepOrStop x 0 1
@[export lean_io_basemutex_try_lock] def mutexTryLock (x : Address) : BaseIO Bool := tryStep x 0 1
@[export lean_io_basemutex_unlock] def mutexUnlock (x : Address) : BaseIO Unit := stepBack x 1

@[export lean_io_baserecmutex_new] def newRecursiveMutex : BaseIO Address := newLock
@[export lean_io_baserecmutex_lock] def recursiveLock (x : Address) : BaseIO Unit := stepOrStop x refused 1
@[export lean_io_baserecmutex_try_lock] def recursiveTryLock (x : Address) : BaseIO Bool := tryStep x refused 1
@[export lean_io_baserecmutex_unlock] def recursiveUnlock (x : Address) : BaseIO Unit := stepBack x 1

@[export lean_io_basesharedmutex_new] def newSharedMutex : BaseIO Address := newLock
@[export lean_io_basesharedmutex_read] def sharedRead (x : Address) : BaseIO Unit := stepOrStop x (writing - 1) 1
@[export lean_io_basesharedmutex_try_read] def sharedTryRead (x : Address) : BaseIO Bool := tryStep x (writing - 1) 1
@[export lean_io_basesharedmutex_unlock_read] def sharedUnlockRead (x : Address) : BaseIO Unit := stepBack x 1
@[export lean_io_basesharedmutex_write] def sharedWrite (x : Address) : BaseIO Unit := stepOrStop x 0 writing
@[export lean_io_basesharedmutex_try_write] def sharedTryWrite (x : Address) : BaseIO Bool := tryStep x 0 writing
@[export lean_io_basesharedmutex_unlock_write] def sharedUnlockWrite (x : Address) : BaseIO Unit := stepBack x writing

@[export lean_io_condvar_new] def newCondition : BaseIO Address := newLock
@[export lean_io_condvar_wait] def conditionWait (_ _ : Address) : BaseIO Unit := deadlock
@[export lean_io_condvar_notify_one] def notifyOne (_ : Address) : BaseIO Unit := pure ()
@[export lean_io_condvar_notify_all] def notifyAll (_ : Address) : BaseIO Unit := pure ()

end Runtime
