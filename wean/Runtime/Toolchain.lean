import Runtime.Low
import Backend.Layout

/-!
What Lean asks of the build it runs in: the bounds of its objects, the defaults of its options.
-/

namespace Runtime
open Backend.Layout

def manualRoot : String := "https://lean-lang.org/doc/reference/4.34.1/"

@[export lean_manual_get_root] def manualRootOf (_ : Unit) : String := manualRoot
@[export lean_get_max_ctor_fields] def mostFields (_ : Unit) : Nat := 256
@[export lean_get_max_ctor_scalars_size] def mostScalarBytes (_ : Unit) : Nat := 1024
@[export lean_get_usize_size] def bytesOfWord (_ : Unit) : Nat := wordBytes
@[export lean_get_max_ctor_tag] def mostTag (_ : Unit) : Nat := 243
@[export lean_closure_max_args] def mostClosureArguments (_ : Unit) : Nat := 16
@[export lean_max_small_nat] def mostSmallNumber (_ : Unit) : Nat := 2 ^ 31 - 1
/-- There is neither: zero says so. -/
@[export lean_libuv_version] def uvVersion (_ : Unit) : Nat := 0
@[export lean_openssl_version] def opensslVersion (_ : Unit) : Nat := 0

@[export lean_internal_get_default_verbose] def verboseByDefault (_ : Unit) : Bool := true
/-- Zero is no limit. -/
@[export lean_internal_get_default_max_memory] def memoryByDefault (_ : Unit) : Nat := 0
@[export lean_internal_get_default_max_heartbeat] def heartbeatsByDefault (_ : Unit) : Nat := 0
@[export lean_internal_get_build_type] def buildType (_ : Unit) : String := "Release"
@[export lean_internal_is_debug] def isDebug (_ : Unit) : Bool := false
@[export lean_internal_is_multi_thread] def isMultiThread (_ : Unit) : Bool := false
@[export lean_internal_has_address_sanitizer] def hasAddressSanitizer (_ : Unit) : Bool := false

end Runtime
