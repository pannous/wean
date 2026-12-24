import wean.Runtime.Low
import wean.Backend.Layout

/-!
What Lean asks of the build it runs in: the bounds of its objects, the defaults of its options.
-/

namespace Runtime
open Backend.Layout

def manualRoot : String := "https://lean-lang.org/doc/reference/4.34.1/"

@[export lean_manual_get_root] def manualRootOf (_ : Unit) : String := manualRoot
@[export lean_get_max_ctor_fields] def mostFields (_ : Unit) : Nat := 256
@[export lean_get_max_ctor_scalars_size] def mostScalarBytes (_ : Unit) : Nat := 1024
@[export lean_get_usize_size] def bytesOfWord (_ : Unit) : Nat := usizeBytes
@[export lean_get_max_ctor_tag] def mostTag (_ : Unit) : Nat := 243
@[export lean_closure_max_args] def mostClosureArguments (_ : Unit) : Nat := 16
/-- As in Lean's module files. A larger one of them may be an object here all the same, which then lasts. -/
@[export lean_max_small_nat] def mostSmallNumber (_ : Unit) : Nat := 2 ^ 63 - 1
/-- The libuv whose ways the runtime follows: 1.52.1, a byte for each part. -/
@[export lean_libuv_version] def uvVersion (_ : Unit) : Nat := 0x013401
/-- There is none: zero says so. -/
@[export lean_openssl_version] def opensslVersion (_ : Unit) : Nat := 0

@[export lean_internal_get_default_verbose] def verboseByDefault (_ : Unit) : Bool := true
/-- Zero is no limit. -/
@[export lean_internal_get_default_max_memory] def memoryByDefault (_ : Unit) : Nat := 0
@[export lean_internal_get_default_max_heartbeat] def heartbeatsByDefault (_ : Unit) : Nat := 0
@[export lean_internal_get_build_type] def buildType (_ : Unit) : String := "Release"
@[export lean_internal_is_debug] def isDebug (_ : Unit) : Bool := false
@[export lean_internal_is_multi_thread] def isMultiThread (_ : Unit) : Bool := false
/-- All that Lean's shell asks this for is whether to return, or else to end the program itself. -/
@[export lean_internal_has_address_sanitizer] def hasAddressSanitizer (_ : Unit) : Bool := true
@[export lean_internal_get_believer_trust_level] def believerLevel (_ : Unit) : UInt32 := 1024

/-- There is one thread, whose stack is the host's. -/
@[export lean_internal_set_thread_stack_size] def setStackSize (_ : USize) : BaseIO Unit := pure ()
/-- There are no assertions to enable. -/
@[export lean_internal_enable_debug] def enableDebug (_ : Address) : BaseIO Unit := pure ()

def refuseLimit (what : String) (limit : USize) : BaseIO Unit := do
  if limit != 0 then stopWith s!"a limit of {what} is not supported"
@[export lean_internal_set_max_memory] def limitMemory (bytes : USize) : BaseIO Unit := refuseLimit "memory" bytes
@[export lean_internal_set_max_heartbeat] def limitHeartbeats (count : USize) : BaseIO Unit :=
  refuseLimit "heartbeats" count

/-! ## Flags of a C compiler, which has no part in it -/

@[export lean_get_leanc_extra_flags] def compilerFlags (_ : Unit) : String := ""
@[export lean_get_leanc_internal_flags] def ownCompilerFlags (_ : Unit) : String := ""
@[export lean_get_linker_flags] def linkerFlags (_ : Bool) : String := ""
@[export lean_get_internal_linker_flags] def ownLinkerFlags (_ : Unit) : String := ""

end Runtime
