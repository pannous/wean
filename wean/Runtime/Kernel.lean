import Runtime.Terms.Shared
import Kernel.Environment
import Kernel.CasesOn

/-!
Wean's kernel behind the names Lean's elaborator calls it by (lean/src/library/elab_environment.cpp).
-/

namespace Runtime.ForElaborator
open Lean (Declaration LocalContext Expr)
open Lean.Kernel (Exception)
open Runtime.Terms (lent)

@[extern "lean_elab_environment_to_kernel_env"] opaque ofElaborator (env : Lean.Environment) : Lean.Kernel.Environment
@[extern "lean_elab_environment_update_base_after_kernel_add"]
opaque withAdded (env : Lean.Environment) (added : Lean.Kernel.Environment) (declaration : Declaration) : Lean.Environment

/-- The elaborator's environment with the declaration too. -/
unsafe def elaboratorAdds (env : Lean.Environment) (declaration : Declaration) (checked : Bool) : Except Exception Lean.Environment :=
  return withAdded env (← Kernel.added (ofElaborator env) declaration checked) declaration

/-! The limits on time and depth are the kernel's own (Kernel/Check.lean). -/

@[export lean_add_decl]
unsafe def add (env : Lean.Kernel.Environment) (_mostHeartbeats _deepest : USize) (declaration _cancelled : Address) :
    BaseIO (Except Exception Lean.Kernel.Environment) :=
  return Kernel.added env (← lent declaration)

@[export lean_add_decl_without_checking]
unsafe def addUnchecked (env : Lean.Kernel.Environment) (declaration : Address) : BaseIO (Except Exception Lean.Kernel.Environment) :=
  return Kernel.added env (← lent declaration) (checked := false)

@[export lean_elab_add_decl]
unsafe def elaboratorAdd (env : Lean.Environment) (_mostHeartbeats _deepest : USize) (declaration _cancelled : Address) :
    BaseIO (Except Exception Lean.Environment) :=
  return elaboratorAdds env (← lent declaration) true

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
