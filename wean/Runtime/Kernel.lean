import Runtime.Terms.Shared
import Kernel.Environment
import Kernel.CasesOn

/-!
Wean's kernel behind the names Lean's elaborator calls it by (lean/src/library/elab_environment.cpp).
-/

namespace Runtime.ForElaborator
open Lean (Declaration LocalContext Expr)
open Lean.Kernel (Exception)
open Runtime.Terms (lent countedAs)

@[extern "lean_elab_environment_to_kernel_env"] opaque ofElaborator (env : Lean.Environment) : Lean.Kernel.Environment
@[extern "lean_elab_environment_update_base_after_kernel_add"]
opaque withAdded (env : Lean.Environment) (added : Lean.Kernel.Environment) (declaration : Declaration) : Lean.Environment

/-- The elaborator's environment with the declaration too. -/
unsafe def elaboratorAdds (env : Lean.Environment) (declaration : Declaration) (checked : Bool)
    (limits : Kernel.Limits := {}) : Except Exception Lean.Environment :=
  return withAdded env (← Kernel.added (ofElaborator env) declaration checked limits) declaration

/-- The objects this kernel makes where Lean's makes one: 7 to 10 (`probes/kernel/heartbeats.lean`). -/
def objectsPerHeartbeat := 8

/-- The kernel's work counts for who asks, as Lean's kernel's does. -/
@[noinline] def kernelWork {α : Type} (answer : Unit → BaseIO α) : BaseIO α :=
  countedAs (· / objectsPerHeartbeat.toUInt64) (answer ())

/-- What the thread did before counts too: `mostHeartbeats` is for both. -/
def limitsOf (mostHeartbeats deepest : USize) (cancelled : Address) : BaseIO Kernel.Limits := do
  let before ← IO.getNumHeartbeats
  let mostObjects := if mostHeartbeats == 0 then none
    else some (before + (mostHeartbeats.toNat - before) * objectsPerHeartbeat)
  return { mostObjects, mostDepth := deepest.toNat, cancelled := ← lent cancelled }

@[export lean_add_decl]
unsafe def add (env : Lean.Kernel.Environment) (mostHeartbeats deepest : USize) (declaration cancelled : Address) :
    BaseIO (Except Exception Lean.Kernel.Environment) := kernelWork fun _ => do
  return Kernel.added env (← lent declaration) (limits := ← limitsOf mostHeartbeats deepest cancelled)

@[export lean_add_decl_without_checking]
unsafe def addUnchecked (env : Lean.Kernel.Environment) (declaration : Address) : BaseIO (Except Exception Lean.Kernel.Environment) :=
  return Kernel.added env (← lent declaration) (checked := false)

@[export lean_elab_add_decl]
unsafe def elaboratorAdd (env : Lean.Environment) (mostHeartbeats deepest : USize) (declaration cancelled : Address) :
    BaseIO (Except Exception Lean.Environment) := kernelWork fun _ => do
  return elaboratorAdds env (← lent declaration) true (← limitsOf mostHeartbeats deepest cancelled)

@[export lean_elab_add_decl_without_checking]
unsafe def elaboratorAddUnchecked (env : Lean.Environment) (declaration : Address) : BaseIO (Except Exception Lean.Environment) :=
  return elaboratorAdds env (← lent declaration) false

@[export lean_kernel_is_def_eq]
unsafe def isDefEq (env : Lean.Environment) (context : LocalContext) (left right : Expr) : Except Exception Bool :=
  Kernel.isDefEq (ofElaborator env) context left right

@[export lean_kernel_whnf]
unsafe def whnf (env : Lean.Environment) (context : LocalContext) (term : Expr) : Except Exception Expr :=
  Kernel.whnfOf (ofElaborator env) context term

@[export lean_kernel_check]
unsafe def check (env : Lean.Environment) (context : LocalContext) (term : Expr) : Except Exception Expr :=
  Kernel.typeOfTerm (ofElaborator env) context term

@[export lean_mk_cases_on]
def casesOn (env : Lean.Kernel.Environment) (name : Address) : BaseIO (Except Exception Declaration) :=
  return Kernel.CasesOn.make env (← lent name)

end Runtime.ForElaborator
